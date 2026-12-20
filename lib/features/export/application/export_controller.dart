import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/media_probe_service.dart';
import '../../../core/services/video_export_service.dart';
import '../../../core/utils/isolate_tasks.dart';
import '../../editor/domain/project_models.dart';

enum ExportPhase {
  preparing,
  rendering,
  saving,
  done,
  cancelled,
  error,
}

@immutable
class ExportState {
  const ExportState({
    this.phase = ExportPhase.preparing,
    this.progress = 0.0,
    this.errorMessage,
  });

  final ExportPhase phase;
  final double progress;
  final String? errorMessage;

  ExportState copyWith({
    ExportPhase? phase,
    double? progress,
    String? errorMessage,
  }) {
    return ExportState(
      phase: phase ?? this.phase,
      progress: progress ?? this.progress,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

/// Orchestrates a single export session: probes missing stream metadata,
/// delegates rendering to [VideoExportService], saves the finished MP4 to
/// the device gallery via [Gal], and deletes the temporary render file.
class ExportSessionController {
  ExportSessionController({
    required this.project,
    required this.exportService,
    required this.probeService,
  });

  final ProjectDocument project;
  final VideoExportService exportService;
  final MediaProbeService probeService;

  final ValueNotifier<ExportState> state = ValueNotifier(const ExportState());
  ExportTask? _task;
  bool _cancelled = false;
  bool _disposed = false;

  Future<void> start() async {
    _cancelled = false;
    _emit(const ExportState(phase: ExportPhase.preparing, progress: 0));

    try {
      // Request gallery save permission up front so the render doesn't finish
      // only to fail on save.
      final granted = await Gal.hasPermission(toAlbum: true) ||
          await Gal.requestPermission(toAlbum: true);
      if (!granted) {
        _emit(const ExportState(
          phase: ExportPhase.error,
          errorMessage: 'Gallery permission is required to save your exported video.',
        ));
        return;
      }

      final segments = <ExportSegment>[];
      for (final clip in project.clips) {
        if (_cancelled) {
          _emit(const ExportState(phase: ExportPhase.cancelled));
          return;
        }
        if (!await File(clip.path).exists()) {
          _emit(const ExportState(
            phase: ExportPhase.error,
            errorMessage: 'One of the source media files is no longer available on this device.',
          ));
          return;
        }
        final hasAudio = clip.isImage
            ? false
            : (clip.hasAudio ?? (await probeService.probe(clip.path)).hasAudio);

        segments.add(
          ExportSegment(
            path: clip.path,
            isStill: clip.isImage,
            inPoint: clip.inPoint,
            outPoint: clip.outPoint,
            speed: clip.speed,
            volume: clip.effectiveVolume,
            hasAudio: hasAudio,
          ),
        );
      }

      if (_cancelled) {
        _emit(const ExportState(phase: ExportPhase.cancelled));
        return;
      }

      final dims = project.dimensions;
      final job = ExportJob(
        segments: segments,
        width: dims.width,
        height: dims.height,
        fps: project.fps.value,
        backgroundColor: project.background.color,
        blurBackground: project.background.type == CanvasBackgroundType.blur,
      );

      _emit(const ExportState(phase: ExportPhase.rendering, progress: 0));
      final task = exportService.start(job);
      _task = task;

      void onProgress() {
        if (!_disposed && state.value.phase == ExportPhase.rendering) {
          _emit(ExportState(phase: ExportPhase.rendering, progress: task.progress.value));
        }
      }

      task.progress.addListener(onProgress);
      final result = await task.result;
      task.progress.removeListener(onProgress);
      _task = null;

      if (_disposed) return;

      switch (result.status) {
        case ExportStatus.cancelled:
          _emit(const ExportState(phase: ExportPhase.cancelled));
          return;
        case ExportStatus.failed:
          _emit(ExportState(
            phase: ExportPhase.error,
            errorMessage: result.message ?? 'Export failed.',
          ));
          return;
        case ExportStatus.success:
          final outputPath = result.outputPath;
          if (outputPath == null) {
            _emit(const ExportState(
              phase: ExportPhase.error,
              errorMessage: 'Export finished without an output file.',
            ));
            return;
          }
          _emit(const ExportState(phase: ExportPhase.saving, progress: 1));
          try {
            await Gal.putVideo(outputPath, album: AppConstants.galleryAlbum);
            _emit(const ExportState(phase: ExportPhase.done, progress: 1));
          } finally {
            // Always clean up temporary render output.
            unawaited(IsolateTasks.deletePaths([outputPath]));
          }
      }
    } catch (e) {
      _emit(ExportState(
        phase: ExportPhase.error,
        errorMessage: 'Export error: $e',
      ));
    }
  }

  Future<void> cancel() async {
    _cancelled = true;
    await _task?.cancel();
  }

  void _emit(ExportState next) {
    if (!_disposed) state.value = next;
  }

  void dispose() {
    _disposed = true;
    unawaited(_task?.cancel());
    state.dispose();
  }
}

/// Factory helper so callers don't couple directly to concrete services.
ExportSessionController createExportSession(WidgetRef ref, ProjectDocument project) {
  return ExportSessionController(
    project: project,
    exportService: ref.read(videoExportServiceProvider),
    probeService: ref.read(mediaProbeServiceProvider),
  );
}
