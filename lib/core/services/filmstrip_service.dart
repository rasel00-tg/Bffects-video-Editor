import 'dart:async';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../constants/app_constants.dart';
import '../utils/isolate_tasks.dart';

/// Extracted thumbnail strip for one source file.
@immutable
class Filmstrip {
  const Filmstrip({required this.frames, required this.sourceDuration, this.isStill = false});

  /// Frame image paths ordered by time. Frame `i` represents
  /// `[i * interval, (i + 1) * interval)` of the source.
  final List<String> frames;
  final Duration sourceDuration;
  final bool isStill;

  String? frameAt(Duration sourceTime) {
    if (frames.isEmpty) return null;
    if (isStill || frames.length == 1) return frames.first;
    final us = sourceDuration.inMicroseconds;
    if (us <= 0) return frames.first;
    final i = (sourceTime.inMicroseconds / us * frames.length).floor();
    return frames[i.clamp(0, frames.length - 1)];
  }
}

@immutable
class FilmstripRequest {
  const FilmstripRequest({required this.path, required this.isStill, required this.sourceDuration});

  final String path;
  final bool isStill;
  final Duration sourceDuration;

  @override
  bool operator ==(Object other) =>
      other is FilmstripRequest &&
      other.path == path &&
      other.isStill == isStill &&
      other.sourceDuration == sourceDuration;

  @override
  int get hashCode => Object.hash(path, isStill, sourceDuration);
}

/// Generates filmstrip frames with FFmpeg on native threads and persists them
/// in a disk cache keyed by the source file's identity. Disk usage is bounded
/// by an LRU prune that runs on a background isolate after startup.
class FilmstripService {
  FilmstripService();

  static const int _maxConcurrent = 2;

  final Map<String, Future<Filmstrip?>> _inFlight = {};
  final List<Completer<void>> _waiters = [];
  int _running = 0;
  Directory? _root;

  Future<Directory> _rootDir() async {
    if (_root != null) return _root!;
    final base = await getApplicationCacheDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}filmstrips');
    if (!await dir.exists()) await dir.create(recursive: true);
    return _root = dir;
  }

  /// Bounded disk cache maintenance. Call after the first frame.
  Future<void> prune() async {
    final root = await _rootDir();
    await IsolateTasks.pruneDirectory(root.path, AppConstants.diskCacheMaxBytes);
  }

  Future<Filmstrip?> load(FilmstripRequest req) {
    if (req.isStill) {
      return SynchronousFuture(
        Filmstrip(frames: [req.path], sourceDuration: req.sourceDuration, isStill: true),
      );
    }
    final key = '${req.path}|${req.sourceDuration.inMilliseconds}';
    return _inFlight[key] ??= _generate(req).whenComplete(() => _inFlight.remove(key));
  }

  Future<Filmstrip?> _generate(FilmstripRequest req) async {
    final source = File(req.path);
    if (!await source.exists()) return null;
    final stat = await source.stat();
    final root = await _rootDir();
    final id = _fnv1a('${req.path}|${stat.size}|${stat.modified.millisecondsSinceEpoch}');
    final sep = Platform.pathSeparator;
    final dirPath = '${root.path}$sep$id';
    final marker = File('$dirPath${sep}done');

    if (await marker.exists()) {
      final frames = await IsolateTasks.listSortedFiles(dirPath, '.jpg');
      if (frames.isNotEmpty) {
        // Touch the marker so LRU pruning sees this strip as recently used.
        unawaited(marker.writeAsString('${DateTime.now().millisecondsSinceEpoch}'));
        return Filmstrip(frames: frames, sourceDuration: req.sourceDuration);
      }
    }

    await _acquire();
    try {
      final workPath = '$dirPath.work';
      await IsolateTasks.deletePaths([workPath, dirPath]);
      await Directory(workPath).create(recursive: true);

      final seconds = req.sourceDuration.inMilliseconds / 1000.0;
      final count = seconds
          .ceil()
          .clamp(AppConstants.filmstripFramesMin, AppConstants.filmstripFramesMax);
      final rate = seconds <= 0 ? 1.0 : count / seconds;

      final args = <String>[
        '-hide_banner',
        '-loglevel', 'error',
        '-y',
        // Keyframe-only decode is far cheaper for long sources and is plenty
        // for thumbnail density.
        if (seconds > 20) ...['-skip_frame', 'nokey'],
        '-i', req.path,
        '-an', '-sn', '-dn',
        '-vf', 'fps=${rate.toStringAsFixed(5)},scale=-2:${AppConstants.filmstripFrameHeight}',
        '-frames:v', '$count',
        '-q:v', '6',
        '$workPath${sep}f_%03d.jpg',
      ];

      final done = Completer<bool>();
      await FFmpegKit.executeWithArgumentsAsync(args, (session) async {
        final rc = await session.getReturnCode();
        if (!done.isCompleted) done.complete(ReturnCode.isSuccess(rc));
      });
      final ok = await done.future;
      if (!ok) {
        await IsolateTasks.deletePaths([workPath]);
        return null;
      }
      await Directory(workPath).rename(dirPath);
      await File('$dirPath${sep}done').writeAsString('${DateTime.now().millisecondsSinceEpoch}');
      final frames = await IsolateTasks.listSortedFiles(dirPath, '.jpg');
      if (frames.isEmpty) return null;
      return Filmstrip(frames: frames, sourceDuration: req.sourceDuration);
    } catch (_) {
      return null;
    } finally {
      _release();
    }
  }

  Future<void> _acquire() async {
    if (_running < _maxConcurrent) {
      _running++;
      return;
    }
    final c = Completer<void>();
    _waiters.add(c);
    await c.future;
  }

  void _release() {
    if (_waiters.isNotEmpty) {
      _waiters.removeAt(0).complete();
    } else {
      _running--;
    }
  }

  static String _fnv1a(String input) {
    var h1 = 0x811c9dc5;
    var h2 = 0x050c5d1f;
    const prime = 0x01000193;
    for (final unit in input.codeUnits) {
      h1 = ((h1 ^ unit) * prime) & 0xFFFFFFFF;
      h2 = ((h2 ^ (unit + 17)) * prime) & 0xFFFFFFFF;
    }
    return '${h1.toRadixString(16).padLeft(8, '0')}${h2.toRadixString(16).padLeft(8, '0')}';
  }
}

final filmstripServiceProvider = Provider<FilmstripService>((ref) => FilmstripService());

/// Per-source filmstrip, auto-disposed once no timeline clip watches it.
final filmstripProvider = FutureProvider.autoDispose.family<Filmstrip?, FilmstripRequest>(
  (ref, req) => ref.watch(filmstripServiceProvider).load(req),
);
