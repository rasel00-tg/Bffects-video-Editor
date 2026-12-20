import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/utils/time_format.dart';
import '../../home/data/project_repository.dart';
import '../../media_picker/application/media_picker_controller.dart';
import '../domain/project_models.dart';

/// Active bottom-bar context in the editor.
enum EditorToolbarMode {
  root,
  edit,
  canvas,
}

@immutable
class EditorState {
  const EditorState({
    required this.project,
    this.selectedClipId,
    this.toolbarMode = EditorToolbarMode.root,
    this.canUndo = false,
    this.canRedo = false,
    this.isDirty = false,
    this.isTrimming = false,
  });

  final ProjectDocument project;
  final String? selectedClipId;
  final EditorToolbarMode toolbarMode;
  final bool canUndo;
  final bool canRedo;
  final bool isDirty;
  final bool isTrimming;

  MediaClip? get selectedClip {
    final id = selectedClipId;
    if (id == null) return null;
    for (final c in project.clips) {
      if (c.id == id) return c;
    }
    return null;
  }

  int get selectedClipIndex {
    final id = selectedClipId;
    if (id == null) return -1;
    return project.indexOfClip(id);
  }

  EditorState copyWith({
    ProjectDocument? project,
    String? Function()? selectedClipId,
    EditorToolbarMode? toolbarMode,
    bool? canUndo,
    bool? canRedo,
    bool? isDirty,
    bool? isTrimming,
  }) {
    return EditorState(
      project: project ?? this.project,
      selectedClipId: selectedClipId != null ? selectedClipId() : this.selectedClipId,
      toolbarMode: toolbarMode ?? this.toolbarMode,
      canUndo: canUndo ?? this.canUndo,
      canRedo: canRedo ?? this.canRedo,
      isDirty: isDirty ?? this.isDirty,
      isTrimming: isTrimming ?? this.isTrimming,
    );
  }
}

/// Manages the active [ProjectDocument], its undo/redo stack, clip mutations,
/// and debounced local auto-save.
///
/// High-frequency playhead ticks live in a dedicated [ValueNotifier<Duration>]
/// (`playhead`) rather than inside [EditorState], so scrubbing and playback at
/// 60/120fps never trigger Riverpod state rebuilds across the widget tree.
class EditorController extends Notifier<EditorState> {
  EditorController(this._initial);

  final ProjectDocument _initial;

  final ValueNotifier<Duration> playhead = ValueNotifier(Duration.zero);
  final ValueNotifier<bool> isPlaying = ValueNotifier(false);
  final ValueNotifier<double> pixelsPerSecond =
      ValueNotifier(AppConstants.defaultPixelsPerSecond);

  final List<ProjectDocument> _undoStack = [];
  final List<ProjectDocument> _redoStack = [];
  ProjectDocument? _trimSnapshot;
  Timer? _saveDebounce;

  @override
  EditorState build() {
    ref.onDispose(() {
      _saveDebounce?.cancel();
      playhead.dispose();
      isPlaying.dispose();
      pixelsPerSecond.dispose();
    });
    Future.microtask(_relinkMissingFiles);
    return EditorState(project: _initial);
  }

  Future<void> _relinkMissingFiles() async {
    final clips = state.project.clips;
    var changed = false;
    final updated = <MediaClip>[];
    for (final c in clips) {
      if (!await File(c.path).exists() && c.assetId != null) {
        final relinked = await MediaImportService.relink(c);
        if (relinked.path != c.path) changed = true;
        updated.add(relinked);
      } else {
        updated.add(c);
      }
    }
    if (changed && ref.mounted) {
      state = state.copyWith(project: state.project.copyWith(clips: updated));
      _scheduleSave();
    }
  }

  void _commit(ProjectDocument next, {bool recordUndo = true}) {
    if (recordUndo) {
      _undoStack.add(state.project);
      if (_undoStack.length > AppConstants.undoLimit) {
        _undoStack.removeAt(0);
      }
      _redoStack.clear();
    }
    final stamped = next.copyWith(updatedAt: DateTime.now());
    final selectedStillExists =
        state.selectedClipId != null && stamped.indexOfClip(state.selectedClipId!) >= 0;
    state = state.copyWith(
      project: stamped,
      selectedClipId: () => selectedStillExists ? state.selectedClipId : null,
      toolbarMode: selectedStillExists || state.toolbarMode != EditorToolbarMode.edit
          ? state.toolbarMode
          : EditorToolbarMode.root,
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
      isDirty: true,
    );
    _clampPlayhead();
    _scheduleSave();
  }

  void _clampPlayhead() {
    final maxDur = state.project.duration;
    if (playhead.value > maxDur) {
      playhead.value = maxDur;
    } else if (playhead.value < Duration.zero) {
      playhead.value = Duration.zero;
    }
  }

  void _scheduleSave() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 600), saveNow);
  }

  Future<void> saveNow() async {
    _saveDebounce?.cancel();
    if (!ref.mounted) return;
    await ref.read(projectRepositoryProvider).save(state.project);
    if (ref.mounted) {
      state = state.copyWith(isDirty: false);
    }
  }

  void updateCoverIfMissing(String framePath) {
    if (state.project.coverPath == framePath) return;
    if (state.project.coverPath != null && File(state.project.coverPath!).existsSync()) {
      return;
    }
    state = state.copyWith(project: state.project.copyWith(coverPath: framePath));
    _scheduleSave();
  }

  // ---- Selection & Toolbar ----

  void selectClip(String? clipId) {
    if (state.selectedClipId == clipId) return;
    state = state.copyWith(
      selectedClipId: () => clipId,
      toolbarMode: clipId != null
          ? EditorToolbarMode.edit
          : (state.toolbarMode == EditorToolbarMode.edit
              ? EditorToolbarMode.root
              : state.toolbarMode),
    );
  }

  void setToolbarMode(EditorToolbarMode mode) {
    if (mode == EditorToolbarMode.edit && state.selectedClipId == null) {
      final idx = state.project.indexAt(playhead.value);
      final target = idx >= 0 ? state.project.clips[idx].id : null;
      state = state.copyWith(
        selectedClipId: () => target,
        toolbarMode: target != null ? EditorToolbarMode.edit : EditorToolbarMode.root,
      );
      return;
    }
    state = state.copyWith(toolbarMode: mode);
  }

  void exitSubmenu() {
    state = state.copyWith(
      toolbarMode: EditorToolbarMode.root,
      selectedClipId: () => null,
    );
  }

  // ---- Undo / Redo ----

  void undo() {
    if (_undoStack.isEmpty) return;
    isPlaying.value = false;
    _redoStack.add(state.project);
    final prev = _undoStack.removeLast();
    final selectedExists =
        state.selectedClipId != null && prev.indexOfClip(state.selectedClipId!) >= 0;
    state = state.copyWith(
      project: prev,
      selectedClipId: () => selectedExists ? state.selectedClipId : null,
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
      isDirty: true,
    );
    _clampPlayhead();
    _scheduleSave();
  }

  void redo() {
    if (_redoStack.isEmpty) return;
    isPlaying.value = false;
    _undoStack.add(state.project);
    final next = _redoStack.removeLast();
    final selectedExists =
        state.selectedClipId != null && next.indexOfClip(state.selectedClipId!) >= 0;
    state = state.copyWith(
      project: next,
      selectedClipId: () => selectedExists ? state.selectedClipId : null,
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
      isDirty: true,
    );
    _clampPlayhead();
    _scheduleSave();
  }

  // ---- Project Settings ----

  void setResolution(ExportResolution resolution) {
    if (state.project.resolution == resolution) return;
    _commit(state.project.copyWith(resolution: resolution));
  }

  void setFps(ExportFps fps) {
    if (state.project.fps == fps) return;
    _commit(state.project.copyWith(fps: fps));
  }

  void setAspectRatio(CanvasAspectRatio ratio) {
    if (state.project.aspectRatio == ratio) return;
    _commit(state.project.copyWith(aspectRatio: ratio));
  }

  void setBackground(CanvasBackground background) {
    if (state.project.background == background) return;
    _commit(state.project.copyWith(background: background));
  }

  // ---- Clip Operations ----

  void appendClips(List<MediaClip> newClips) {
    if (newClips.isEmpty) return;
    final next = [...state.project.clips, ...newClips];
    _commit(state.project.copyWith(clips: next));
  }

  /// Splits the selected clip (or the clip under the playhead) at [playhead].
  /// Returns `true` if a split occurred.
  bool splitAtPlayhead() {
    isPlaying.value = false;
    final clips = state.project.clips;
    if (clips.isEmpty) return false;

    final t = playhead.value;
    int index = state.selectedClipIndex;
    if (index < 0) index = state.project.indexAt(t);
    if (index < 0 || index >= clips.length) return false;

    final clip = clips[index];
    final start = state.project.startOf(index);
    final offset = t - start;
    if (offset < AppConstants.minClipDuration ||
        clip.duration - offset < AppConstants.minClipDuration) {
      return false;
    }

    final splitSource = clip.sourcePositionAt(offset);
    final left = clip.copyWith(outPoint: splitSource);
    final right = clip.copyWith(
      id: IdGenerator.next(),
      inPoint: clip.isImage ? Duration.zero : splitSource,
      outPoint: clip.isImage ? (clip.outPoint - splitSource) : clip.outPoint,
    );

    final updated = [...clips]
      ..removeAt(index)
      ..insertAll(index, [left, right]);

    _commit(state.project.copyWith(clips: updated));
    state = state.copyWith(selectedClipId: () => right.id);
    return true;
  }

  /// Begins a continuous trim gesture; snapshots the document once for undo.
  void beginTrim() {
    isPlaying.value = false;
    _trimSnapshot = state.project;
    state = state.copyWith(isTrimming: true);
  }

  /// Live trim update while dragging a left or right handle.
  /// [deltaTimeline] is the change in timeline duration (positive = right).
  void updateTrim({
    required String clipId,
    required bool isLeft,
    required Duration deltaTimeline,
  }) {
    final clips = state.project.clips;
    final idx = clips.indexWhere((c) => c.id == clipId);
    if (idx < 0) return;
    final clip = clips[idx];
    final deltaSource = Duration(
      microseconds: (deltaTimeline.inMicroseconds * clip.speed).round(),
    );

    final minSource = Duration(
      microseconds: (AppConstants.minClipDuration.inMicroseconds * clip.speed).round(),
    );

    Duration newIn = clip.inPoint;
    Duration newOut = clip.outPoint;

    if (isLeft) {
      if (clip.isImage) {
        // Still images trim by adjusting outPoint while keeping inPoint at 0.
        final target = (clip.outPoint - deltaSource)
            .clamp(minSource, AppConstants.maxImageDuration);
        newOut = target;
      } else {
        final maxIn = clip.outPoint - minSource;
        newIn = (clip.inPoint + deltaSource).clamp(Duration.zero, maxIn);
      }
    } else {
      final minOut = clip.inPoint + minSource;
      final maxOut = clip.isImage ? AppConstants.maxImageDuration : clip.sourceDuration;
      newOut = (clip.outPoint + deltaSource).clamp(minOut, maxOut);
    }

    if (newIn == clip.inPoint && newOut == clip.outPoint) return;

    final updated = [...clips];
    updated[idx] = clip.copyWith(inPoint: newIn, outPoint: newOut);
    state = state.copyWith(
      project: state.project.copyWith(clips: updated, updatedAt: DateTime.now()),
      isDirty: true,
    );
    _clampPlayhead();
  }

  void endTrim() {
    final snap = _trimSnapshot;
    _trimSnapshot = null;
    if (snap != null && !listEquals(snap.clips, state.project.clips)) {
      _undoStack.add(snap);
      if (_undoStack.length > AppConstants.undoLimit) _undoStack.removeAt(0);
      _redoStack.clear();
      state = state.copyWith(
        isTrimming: false,
        canUndo: _undoStack.isNotEmpty,
        canRedo: false,
      );
      _scheduleSave();
    } else {
      state = state.copyWith(isTrimming: false);
    }
  }

  void deleteClip(String clipId) {
    final clips = state.project.clips;
    final idx = clips.indexWhere((c) => c.id == clipId);
    if (idx < 0) return;
    isPlaying.value = false;
    final updated = [...clips]..removeAt(idx);
    _commit(state.project.copyWith(clips: updated));
  }

  void reorderClip(int oldIndex, int newIndex) {
    final clips = state.project.clips;
    if (oldIndex < 0 || oldIndex >= clips.length) return;
    if (newIndex < 0 || newIndex >= clips.length || oldIndex == newIndex) return;
    isPlaying.value = false;
    final updated = [...clips];
    final item = updated.removeAt(oldIndex);
    updated.insert(newIndex, item);
    _commit(state.project.copyWith(clips: updated));
  }

  void setClipSpeed(String clipId, double speed) {
    final clamped = speed.clamp(AppConstants.minSpeed, AppConstants.maxSpeed);
    final clips = state.project.clips;
    final idx = clips.indexWhere((c) => c.id == clipId);
    if (idx < 0 || clips[idx].speed == clamped) return;
    final updated = [...clips];
    updated[idx] = clips[idx].copyWith(speed: clamped);
    _commit(state.project.copyWith(clips: updated));
  }

  void setClipVolume(String clipId, double volume, {bool? muted}) {
    final clamped = volume.clamp(0.0, AppConstants.maxVolume);
    final clips = state.project.clips;
    final idx = clips.indexWhere((c) => c.id == clipId);
    if (idx < 0) return;
    final c = clips[idx];
    final nextMuted = muted ?? (clamped == 0);
    if (c.volume == clamped && c.muted == nextMuted) return;
    final updated = [...clips];
    updated[idx] = c.copyWith(volume: clamped, muted: nextMuted);
    _commit(state.project.copyWith(clips: updated));
  }

  void toggleMute(String clipId) {
    final clips = state.project.clips;
    final idx = clips.indexWhere((c) => c.id == clipId);
    if (idx < 0) return;
    final c = clips[idx];
    final updated = [...clips];
    updated[idx] = c.copyWith(muted: !c.muted);
    _commit(state.project.copyWith(clips: updated));
  }

  void seekTo(Duration target) {
    playhead.value = target.clamp(Duration.zero, state.project.duration);
  }
}

/// Scoped per open [EditorScreen] via `ProviderScope(overrides: ...)`.
final editorControllerProvider =
    NotifierProvider<EditorController, EditorState>(() => throw UnimplementedError());
