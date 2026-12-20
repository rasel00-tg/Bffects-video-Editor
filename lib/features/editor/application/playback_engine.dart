import 'dart:async';
import 'dart:io';

import 'package:flutter/scheduler.dart';
import 'package:video_player/video_player.dart';

import '../domain/project_models.dart';

/// Snapshot of what the preview canvas should render right now.
class PreviewFrame {
  const PreviewFrame({
    this.clip,
    this.controller,
    this.isReady = false,
  });

  final MediaClip? clip;
  final VideoPlayerController? controller;
  final bool isReady;
}

/// Hardware-accelerated stitched playback engine over `video_player`.
///
/// Key guarantees:
/// - Keeps at most 2 `VideoPlayerController`s alive (active + preloaded next)
///   and disposes every other controller immediately to avoid native decoder
///   exhaustion and memory leaks.
/// - Drives playhead progression from a single `Ticker` so both video clips
///   and still-image clips advance smoothly at display refresh rate.
/// - Throttles scrubbing seeks to avoid saturating the native decoder queue.
class PlaybackEngine {
  PlaybackEngine({
    required this.onPlayheadChanged,
    required this.onPlayingChanged,
    required this.onFrameChanged,
  });

  final void Function(Duration position) onPlayheadChanged;
  final void Function(bool playing) onPlayingChanged;
  final void Function(PreviewFrame frame) onFrameChanged;

  ProjectDocument? _doc;
  Duration _playhead = Duration.zero;
  bool _playing = false;
  bool _disposed = false;

  /// Active and preloaded controllers keyed by clip id.
  final Map<String, VideoPlayerController> _pool = {};
  final Map<String, Future<VideoPlayerController?>> _initializing = {};

  String? _activeClipId;
  Ticker? _ticker;
  Duration? _lastTick;
  DateTime _lastScrubSeek = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _trailingScrubTimer;
  int _syncToken = 0;

  void attachTicker(TickerProvider vsync) {
    _ticker?.dispose();
    _ticker = vsync.createTicker(_onTick);
  }

  /// Syncs the engine with an updated [ProjectDocument]. Disposes controllers
  /// belonging to deleted clips and refreshes the active frame.
  void updateDocument(ProjectDocument doc, Duration currentPlayhead) {
    if (_disposed) return;
    _doc = doc;
    _playhead = currentPlayhead;

    final liveIds = doc.clips.map((c) => c.id).toSet();
    final stale = _pool.keys.where((id) => !liveIds.contains(id)).toList();
    for (final id in stale) {
      _disposeController(id);
    }

    if (doc.clips.isEmpty) {
      _setPlaying(false);
      _activeClipId = null;
      onFrameChanged(const PreviewFrame());
      return;
    }

    _syncActiveClip(seek: !_playing);
  }

  Future<void> togglePlay() async {
    if (_playing) {
      await pause();
    } else {
      await play();
    }
  }

  Future<void> play() async {
    final doc = _doc;
    if (_disposed || doc == null || doc.clips.isEmpty) return;

    // Restart from 0 if playhead is at the end.
    if (_playhead >= doc.duration - const Duration(milliseconds: 30)) {
      _playhead = Duration.zero;
      onPlayheadChanged(_playhead);
    }

    _setPlaying(true);
    await _syncActiveClip(seek: true, startPlayback: true);
    _lastTick = null;
    if (_playing && _ticker != null && !_ticker!.isActive) {
      _ticker!.start();
    }
  }

  Future<void> pause() async {
    if (!_playing) return;
    _setPlaying(false);
    _ticker?.stop();
    _lastTick = null;
    final ctrl = _activeClipId != null ? _pool[_activeClipId!] : null;
    if (ctrl != null && ctrl.value.isInitialized && ctrl.value.isPlaying) {
      await ctrl.pause();
    }
  }

  /// Called when the user scrubs the timeline or taps a seek target.
  void scrubTo(Duration target) {
    final doc = _doc;
    if (_disposed || doc == null) return;
    if (_playing) {
      unawaited(pause());
    }
    _playhead = target;
    _trailingScrubTimer?.cancel();

    final now = DateTime.now();
    if (now.difference(_lastScrubSeek).inMilliseconds >= 45) {
      _lastScrubSeek = now;
      unawaited(_syncActiveClip(seek: true));
    } else {
      _trailingScrubTimer = Timer(const Duration(milliseconds: 50), () {
        if (!_disposed && !_playing) {
          _lastScrubSeek = DateTime.now();
          unawaited(_syncActiveClip(seek: true));
        }
      });
    }
  }

  void _setPlaying(bool v) {
    if (_playing == v) return;
    _playing = v;
    onPlayingChanged(v);
  }

  void _onTick(Duration elapsed) {
    if (_disposed || !_playing) return;
    final doc = _doc;
    if (doc == null || doc.clips.isEmpty) {
      unawaited(pause());
      return;
    }

    final prev = _lastTick;
    _lastTick = elapsed;
    if (prev == null) return;
    final dt = elapsed - prev;

    final idx = doc.indexAt(_playhead);
    if (idx < 0) {
      unawaited(pause());
      return;
    }
    final clip = doc.clips[idx];
    final clipStart = doc.startOf(idx);
    final clipEnd = clipStart + clip.duration;

    Duration nextPos;
    final ctrl = _pool[clip.id];
    if (clip.isVideo && ctrl != null && ctrl.value.isInitialized && ctrl.value.isPlaying) {
      // Lock timeline playhead to the hardware decoder clock for A/V sync.
      final sourceOffset = ctrl.value.position - clip.inPoint;
      final timelineOffset = Duration(
        microseconds: (sourceOffset.inMicroseconds / clip.speed).round(),
      );
      nextPos = clipStart + timelineOffset;
      if (nextPos < _playhead) {
        // Avoid minor backwards jitter while decoder warms up.
        nextPos = _playhead + dt;
      }
    } else {
      nextPos = _playhead + dt;
    }

    if (nextPos >= doc.duration) {
      _playhead = doc.duration;
      onPlayheadChanged(_playhead);
      unawaited(pause());
      return;
    }

    _playhead = nextPos;
    onPlayheadChanged(_playhead);

    if (nextPos >= clipEnd - const Duration(milliseconds: 16)) {
      unawaited(_syncActiveClip(seek: true, startPlayback: true));
    }
  }

  Future<void> _syncActiveClip({
    required bool seek,
    bool startPlayback = false,
  }) async {
    final doc = _doc;
    if (_disposed || doc == null || doc.clips.isEmpty) return;

    final token = ++_syncToken;
    final idx = doc.indexAt(_playhead);
    if (idx < 0) return;

    final clip = doc.clips[idx];
    final clipStart = doc.startOf(idx);
    final offsetInClip = _playhead - clipStart;
    final targetSource = clip.sourcePositionAt(
      offsetInClip < Duration.zero ? Duration.zero : offsetInClip,
    );

    final prevActiveId = _activeClipId;
    _activeClipId = clip.id;

    // Pause previous video controller when switching clips.
    if (prevActiveId != null && prevActiveId != clip.id) {
      final prevCtrl = _pool[prevActiveId];
      if (prevCtrl != null && prevCtrl.value.isInitialized && prevCtrl.value.isPlaying) {
        unawaited(prevCtrl.pause());
      }
    }

    if (clip.isImage) {
      onFrameChanged(PreviewFrame(clip: clip, isReady: true));
      _evictUnused(keepIds: _adjacentIds(doc, idx));
      _preloadNext(doc, idx);
      return;
    }

    // Video clip.
    final existing = _pool[clip.id];
    if (existing != null && existing.value.isInitialized) {
      await _applyVideoParams(existing, clip);
      if (seek) {
        await existing.seekTo(targetSource);
      }
      if (_disposed || token != _syncToken) return;
      onFrameChanged(PreviewFrame(clip: clip, controller: existing, isReady: true));
      if (startPlayback || _playing) {
        await existing.play();
      }
      _evictUnused(keepIds: _adjacentIds(doc, idx));
      _preloadNext(doc, idx);
      return;
    }

    onFrameChanged(PreviewFrame(clip: clip, isReady: false));
    final ctrl = await _ensureController(clip);
    if (_disposed || token != _syncToken || ctrl == null) return;

    await _applyVideoParams(ctrl, clip);
    await ctrl.seekTo(targetSource);
    if (_disposed || token != _syncToken) return;
    onFrameChanged(PreviewFrame(clip: clip, controller: ctrl, isReady: true));
    if (startPlayback || _playing) {
      await ctrl.play();
    }
    _evictUnused(keepIds: _adjacentIds(doc, idx));
    _preloadNext(doc, idx);
  }

  Future<void> _applyVideoParams(VideoPlayerController ctrl, MediaClip clip) async {
    if (!ctrl.value.isInitialized) return;
    // VideoPlayer volume is clamped 0.0..1.0 in preview (export supports up to 2.0x via FFmpeg).
    final previewVol = clip.effectiveVolume.clamp(0.0, 1.0);
    if ((ctrl.value.volume - previewVol).abs() > 0.005) {
      await ctrl.setVolume(previewVol);
    }
    if ((ctrl.value.playbackSpeed - clip.speed).abs() > 0.005) {
      await ctrl.setPlaybackSpeed(clip.speed);
    }
  }

  Set<String> _adjacentIds(ProjectDocument doc, int idx) {
    final ids = <String>{doc.clips[idx].id};
    if (idx + 1 < doc.clips.length) ids.add(doc.clips[idx + 1].id);
    return ids;
  }

  void _preloadNext(ProjectDocument doc, int idx) {
    if (idx + 1 >= doc.clips.length) return;
    final next = doc.clips[idx + 1];
    if (!next.isVideo || _pool.containsKey(next.id) || _initializing.containsKey(next.id)) {
      return;
    }
    unawaited(_ensureController(next).then((ctrl) {
      if (ctrl != null && !_disposed && ctrl.value.isInitialized) {
        unawaited(ctrl.seekTo(next.inPoint));
      }
    }));
  }

  Future<VideoPlayerController?> _ensureController(MediaClip clip) {
    final existing = _pool[clip.id];
    if (existing != null) return Future.value(existing);
    return _initializing[clip.id] ??= () async {
      final file = File(clip.path);
      if (!await file.exists()) return null;
      final ctrl = VideoPlayerController.file(
        file,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      try {
        await ctrl.initialize();
        if (_disposed) {
          await ctrl.dispose();
          return null;
        }
        _pool[clip.id] = ctrl;
        return ctrl;
      } catch (_) {
        await ctrl.dispose();
        return null;
      } finally {
        _initializing.remove(clip.id);
      }
    }();
  }

  void _evictUnused({required Set<String> keepIds}) {
    final toRemove = _pool.keys.where((id) => !keepIds.contains(id)).toList();
    for (final id in toRemove) {
      _disposeController(id);
    }
  }

  void _disposeController(String id) {
    final ctrl = _pool.remove(id);
    if (ctrl != null) {
      unawaited(ctrl.dispose());
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    _trailingScrubTimer?.cancel();
    _ticker?.dispose();
    _ticker = null;
    final controllers = _pool.values.toList();
    _pool.clear();
    for (final c in controllers) {
      await c.dispose();
    }
  }
}
