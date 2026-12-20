import 'dart:async';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_session.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:ffmpeg_kit_flutter_new/statistics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// One segment of the rendered output, already resolved from the timeline.
@immutable
class ExportSegment {
  const ExportSegment({
    required this.path,
    required this.isStill,
    required this.inPoint,
    required this.outPoint,
    required this.speed,
    required this.volume,
    required this.hasAudio,
  });

  final String path;
  final bool isStill;
  final Duration inPoint;
  final Duration outPoint;
  final double speed;

  /// Linear gain, 0.0 – 2.0. Zero renders silence.
  final double volume;
  final bool hasAudio;

  Duration get outputDuration =>
      Duration(microseconds: ((outPoint - inPoint).inMicroseconds / speed).round());
}

@immutable
class ExportJob {
  const ExportJob({
    required this.segments,
    required this.width,
    required this.height,
    required this.fps,
    required this.backgroundColor,
    required this.blurBackground,
  });

  final List<ExportSegment> segments;
  final int width;
  final int height;
  final int fps;

  /// ARGB background colour for letterbox areas.
  final int backgroundColor;
  final bool blurBackground;

  Duration get totalDuration =>
      segments.fold(Duration.zero, (sum, s) => sum + s.outputDuration);
}

enum ExportStatus { success, cancelled, failed }

@immutable
class ExportResult {
  const ExportResult(this.status, {this.outputPath, this.message});

  final ExportStatus status;
  final String? outputPath;
  final String? message;
}

/// Handle to a running render.
abstract interface class ExportTask {
  /// 0.0 – 1.0.
  ValueListenable<double> get progress;

  Future<ExportResult> get result;

  Future<void> cancel();
}

/// Abstract rendering pipeline. The editor never talks to FFmpeg directly, so
/// the engine can be swapped (e.g. for a native AVFoundation / Media3
/// implementation) without touching UI code.
abstract interface class VideoExportService {
  ExportTask start(ExportJob job);
}

class FfmpegVideoExportService implements VideoExportService {
  @override
  ExportTask start(ExportJob job) => _FfmpegExportTask(job)..run();
}

class _FfmpegExportTask implements ExportTask {
  _FfmpegExportTask(this.job);

  final ExportJob job;
  final ValueNotifier<double> _progress = ValueNotifier(0);
  final Completer<ExportResult> _result = Completer();
  int? _sessionId;
  bool _cancelled = false;

  @override
  ValueListenable<double> get progress => _progress;

  @override
  Future<ExportResult> get result => _result.future;

  @override
  Future<void> cancel() async {
    _cancelled = true;
    final id = _sessionId;
    if (id != null) await FFmpegKit.cancel(id);
  }

  List<String> get _encoders => [
        'libx264',
        if (Platform.isAndroid) 'h264_mediacodec',
        if (Platform.isIOS) 'h264_videotoolbox',
        'mpeg4',
      ];

  Future<void> run() async {
    if (job.segments.isEmpty) {
      _finish(const ExportResult(ExportStatus.failed, message: 'Nothing to export'));
      return;
    }
    final dir = await getTemporaryDirectory();
    final out = '${dir.path}${Platform.pathSeparator}'
        'bffects_${DateTime.now().millisecondsSinceEpoch}.mp4';

    String? lastError;
    for (final encoder in _encoders) {
      if (_cancelled) break;
      final args = FfmpegCommandBuilder(job).build(outputPath: out, encoder: encoder);
      final (rc, logs) = await _execute(args);
      if (ReturnCode.isSuccess(rc)) {
        _progress.value = 1;
        _finish(ExportResult(ExportStatus.success, outputPath: out));
        return;
      }
      if (_cancelled || ReturnCode.isCancel(rc)) break;
      lastError = logs;
      // Only fall back to the next encoder when this one is unavailable or
      // failed to initialise (no progress made).
      if (_progress.value > 0.02) break;
    }
    try {
      final f = File(out);
      if (await f.exists()) await f.delete();
    } catch (_) {}
    if (_cancelled) {
      _finish(const ExportResult(ExportStatus.cancelled));
    } else {
      _finish(ExportResult(ExportStatus.failed, message: _summarise(lastError)));
    }
  }

  Future<(ReturnCode?, String?)> _execute(List<String> args) async {
    final totalMs = job.totalDuration.inMilliseconds.clamp(1, 1 << 31);
    final done = Completer<(ReturnCode?, String?)>();
    final FFmpegSession session = await FFmpegKit.executeWithArgumentsAsync(
      args,
      (s) async {
        final rc = await s.getReturnCode();
        String? logs;
        if (!ReturnCode.isSuccess(rc)) logs = await s.getAllLogsAsString();
        if (!done.isCompleted) done.complete((rc, logs));
      },
      null,
      (Statistics stats) {
        final p = stats.getTime() / totalMs;
        if (p.isFinite) _progress.value = p.clamp(0.0, 0.99);
      },
    );
    _sessionId = session.getSessionId();
    if (_cancelled && _sessionId != null) {
      await FFmpegKit.cancel(_sessionId);
    }
    return done.future;
  }

  void _finish(ExportResult r) {
    if (!_result.isCompleted) _result.complete(r);
  }

  String _summarise(String? logs) {
    if (logs == null || logs.trim().isEmpty) return 'Rendering failed';
    final lines = logs.trim().split('\n').where((l) => l.trim().isNotEmpty).toList();
    return lines.isEmpty ? 'Rendering failed' : lines.last.trim();
  }
}

/// Builds the FFmpeg argument list for an [ExportJob]: per-segment
/// trim → speed → fit/pad (or blurred fill) → fps normalisation, audio
/// tempo/gain or generated silence, then a single concat + MP4 encode.
class FfmpegCommandBuilder {
  FfmpegCommandBuilder(this.job);

  final ExportJob job;

  List<String> build({required String outputPath, required String encoder}) {
    final w = job.width;
    final h = job.height;
    final fps = job.fps;
    final args = <String>['-hide_banner', '-y'];
    final graph = StringBuffer();

    for (var i = 0; i < job.segments.length; i++) {
      final s = job.segments[i];
      final dur = _sec(s.outputDuration);
      if (s.isStill) {
        args.addAll(['-loop', '1', '-framerate', '$fps', '-t', dur, '-i', s.path]);
      } else {
        args.addAll(['-ss', _sec(s.inPoint), '-t', _sec(s.outPoint - s.inPoint), '-i', s.path]);
      }

      final speed = s.isStill ? 1.0 : s.speed;
      final pts = 'setpts=(PTS-STARTPTS)/${speed.toStringAsFixed(4)}';
      if (job.blurBackground) {
        graph
          ..write('[$i:v]$pts,split=2[bg$i][fg$i];')
          ..write('[bg$i]scale=$w:$h:force_original_aspect_ratio=increase,crop=$w:$h,boxblur=24:2[bb$i];')
          ..write('[fg$i]scale=$w:$h:force_original_aspect_ratio=decrease:force_divisible_by=2[ff$i];')
          ..write('[bb$i][ff$i]overlay=(W-w)/2:(H-h)/2,');
      } else {
        graph
          ..write('[$i:v]$pts,')
          ..write('scale=$w:$h:force_original_aspect_ratio=decrease:force_divisible_by=2,')
          ..write('pad=$w:$h:(ow-iw)/2:(oh-ih)/2:color=${_hex(job.backgroundColor)},');
      }
      graph.write('setsar=1,fps=$fps,format=yuv420p,trim=duration=$dur,setpts=PTS-STARTPTS[v$i];');

      final audible = s.hasAudio && !s.isStill && s.volume > 0;
      if (audible) {
        graph
          ..write('[$i:a]asetpts=PTS-STARTPTS,')
          ..write(_atempo(speed))
          ..write('volume=${s.volume.toStringAsFixed(3)},')
          ..write('aresample=48000,aformat=sample_fmts=fltp:channel_layouts=stereo,')
          ..write('apad,atrim=duration=$dur,asetpts=PTS-STARTPTS[a$i];');
      } else {
        graph.write('anullsrc=r=48000:cl=stereo,atrim=duration=$dur,'
            'aformat=sample_fmts=fltp:channel_layouts=stereo,asetpts=PTS-STARTPTS[a$i];');
      }
    }

    for (var i = 0; i < job.segments.length; i++) {
      graph.write('[v$i][a$i]');
    }
    graph.write('concat=n=${job.segments.length}:v=1:a=1[outv][outa]');

    args.addAll(['-filter_complex', graph.toString(), '-map', '[outv]', '-map', '[outa]']);
    args.addAll(_videoCodecArgs(encoder));
    args.addAll([
      '-r', '$fps',
      '-pix_fmt', 'yuv420p',
      '-c:a', 'aac',
      '-b:a', '192k',
      '-ar', '48000',
      '-movflags', '+faststart',
      outputPath,
    ]);
    return args;
  }

  List<String> _videoCodecArgs(String encoder) {
    final pixels = job.width * job.height;
    final base = pixels >= 1920 * 1080 * 0.9 ? 12 : 6; // Mbps @30fps
    final bitrate = '${(base * job.fps / 30).round()}M';
    switch (encoder) {
      case 'libx264':
        return ['-c:v', 'libx264', '-preset', 'veryfast', '-crf', '20', '-profile:v', 'high'];
      case 'h264_mediacodec':
      case 'h264_videotoolbox':
        return ['-c:v', encoder, '-b:v', bitrate];
      default:
        return ['-c:v', encoder, '-q:v', '3'];
    }
  }

  static String _atempo(double speed) {
    final parts = <String>[];
    var s = speed;
    while (s > 2.0) {
      parts.add('atempo=2.0');
      s /= 2.0;
    }
    while (s < 0.5) {
      parts.add('atempo=0.5');
      s /= 0.5;
    }
    if ((s - 1.0).abs() > 0.0001) parts.add('atempo=${s.toStringAsFixed(4)}');
    return parts.isEmpty ? '' : '${parts.join(',')},';
  }

  static String _sec(Duration d) => (d.inMicroseconds / 1e6).toStringAsFixed(3);

  static String _hex(int argb) =>
      '0x${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
}

final videoExportServiceProvider =
    Provider<VideoExportService>((ref) => FfmpegVideoExportService());
