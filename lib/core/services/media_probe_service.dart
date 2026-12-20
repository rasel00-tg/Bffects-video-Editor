import 'dart:async';

import 'package:ffmpeg_kit_flutter_new/ffprobe_kit.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

@immutable
class MediaFacts {
  const MediaFacts({required this.hasAudio, this.duration});

  final bool hasAudio;

  /// Precise container duration (gallery APIs only report whole seconds).
  final Duration? duration;
}

/// Lightweight probe for stream facts the gallery does not expose.
/// Probing runs on FFprobe's native thread, never on the UI isolate.
class MediaProbeService {
  final Map<String, Future<MediaFacts>> _cache = {};

  Future<MediaFacts> probe(String path) {
    return _cache[path] ??= () async {
      try {
        final session = await FFprobeKit.getMediaInformation(path);
        final info = session.getMediaInformation();
        if (info == null) return const MediaFacts(hasAudio: false);
        final hasAudio = info.getStreams().any((s) => s.getType() == 'audio');
        final seconds = double.tryParse(info.getDuration() ?? '');
        return MediaFacts(
          hasAudio: hasAudio,
          duration: seconds == null || seconds <= 0
              ? null
              : Duration(microseconds: (seconds * 1e6).round()),
        );
      } catch (_) {
        return const MediaFacts(hasAudio: false);
      }
    }();
  }
}

final mediaProbeServiceProvider = Provider<MediaProbeService>((ref) => MediaProbeService());
