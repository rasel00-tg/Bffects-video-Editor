import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/time_format.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/studio_sheet.dart';
import '../../editor/application/editor_controller.dart';
import '../../editor/domain/project_models.dart';
import 'widgets/clip_filmstrip_tile.dart';
import 'widgets/time_ruler.dart';

/// Interactive multi-track timeline workspace.
///
/// - Fixed center white playhead wrapped in its own [RepaintBoundary].
/// - Smooth horizontal scroll synchronized bidirectionally with the playhead
///   without triggering widget tree rebuilds during playback.
/// - Pinch-to-zoom (`ScaleGestureRecognizer`) anchored around the playhead.
/// - Main video track with filmstrip clips, trim handles, long-press reorder,
///   and append-media button.
/// - Clean reserved tracks below for Audio and Text overlays (future phases).
class TimelineWorkspace extends ConsumerStatefulWidget {
  const TimelineWorkspace({
    super.key,
    required this.onScrub,
    required this.onAddMedia,
  });

  final void Function(Duration target) onScrub;
  final VoidCallback onAddMedia;

  @override
  ConsumerState<TimelineWorkspace> createState() => _TimelineWorkspaceState();
}

class _TimelineWorkspaceState extends ConsumerState<TimelineWorkspace> {
  final ScrollController _scroll = ScrollController();
  bool _syncingFromPlayhead = false;
  bool _userDragging = false;
  double _basePps = AppConstants.defaultPixelsPerSecond;

  @override
  void initState() {
    super.initState();
    final ctrl = ref.read(editorControllerProvider.notifier);
    ctrl.playhead.addListener(_onPlayheadChanged);
    ctrl.pixelsPerSecond.addListener(_onZoomChanged);
  }

  @override
  void dispose() {
    final ctrl = ref.read(editorControllerProvider.notifier);
    ctrl.playhead.removeListener(_onPlayheadChanged);
    ctrl.pixelsPerSecond.removeListener(_onZoomChanged);
    _scroll.dispose();
    super.dispose();
  }

  void _onPlayheadChanged() {
    if (_userDragging || !_scroll.hasClients) return;
    final ctrl = ref.read(editorControllerProvider.notifier);
    final pps = ctrl.pixelsPerSecond.value;
    final targetOffset = (ctrl.playhead.value.inSecondsDouble * pps)
        .clamp(0.0, _scroll.position.maxScrollExtent);
    if ((_scroll.offset - targetOffset).abs() < 0.5) return;
    _syncingFromPlayhead = true;
    _scroll.jumpTo(targetOffset);
    _syncingFromPlayhead = false;
  }

  void _onZoomChanged() {
    if (!_scroll.hasClients) return;
    // Keep playhead anchored under the center line as scale changes.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final ctrl = ref.read(editorControllerProvider.notifier);
      final target = (ctrl.playhead.value.inSecondsDouble * ctrl.pixelsPerSecond.value)
          .clamp(0.0, _scroll.position.maxScrollExtent);
      _syncingFromPlayhead = true;
      _scroll.jumpTo(target);
      _syncingFromPlayhead = false;
    });
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (_syncingFromPlayhead) return false;
    final ctrl = ref.read(editorControllerProvider.notifier);

    if (notification is ScrollStartNotification && notification.dragDetails != null) {
      _userDragging = true;
    } else if (notification is ScrollEndNotification) {
      _userDragging = false;
    }

    if (_userDragging || notification is ScrollUpdateNotification && notification.dragDetails != null) {
      final pps = ctrl.pixelsPerSecond.value;
      final maxDur = ref.read(editorControllerProvider).project.duration;
      final pos = secondsToDuration((notification.metrics.pixels / pps).clamp(0.0, maxDur.inSecondsDouble));
      ctrl.playhead.value = pos;
      widget.onScrub(pos);
    }
    return false;
  }

  void _openReorderSheet(BuildContext context, List<MediaClip> clips) {
    if (clips.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add at least two clips to reorder.'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    Haptics.medium();
    showStudioSheet<void>(
      context,
      title: 'Reorder Clips',
      builder: (_) => _ReorderClipsSheet(
        onReorder: (oldIndex, newIndex) {
          ref.read(editorControllerProvider.notifier).reorderClip(oldIndex, newIndex);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.read(editorControllerProvider.notifier);
    final clips = ref.watch(editorControllerProvider.select((s) => s.project.clips));
    final totalDuration = ref.watch(editorControllerProvider.select((s) => s.project.duration));
    final fps = ref.watch(editorControllerProvider.select((s) => s.project.fps.value));
    final selectedId = ref.watch(editorControllerProvider.select((s) => s.selectedClipId));
    final isTrimming = ref.watch(editorControllerProvider.select((s) => s.isTrimming));

    return LayoutBuilder(
      builder: (context, constraints) {
        final halfWidth = constraints.maxWidth / 2;

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => ctrl.selectClip(null),
          onScaleStart: (details) {
            if (details.pointerCount >= 2) {
              _basePps = ctrl.pixelsPerSecond.value;
            }
          },
          onScaleUpdate: (details) {
            if (details.pointerCount < 2) return;
            final next = (_basePps * details.scale).clamp(
              AppConstants.minPixelsPerSecond,
              AppConstants.maxPixelsPerSecond,
            );
            if ((next - ctrl.pixelsPerSecond.value).abs() > 0.25) {
              ctrl.pixelsPerSecond.value = next;
            }
          },
          child: Container(
            color: AppColors.background,
            child: Stack(
              children: [
                NotificationListener<ScrollNotification>(
                  onNotification: _handleScrollNotification,
                  child: ValueListenableBuilder<double>(
                    valueListenable: ctrl.pixelsPerSecond,
                    builder: (context, pps, _) {
                      return SingleChildScrollView(
                        controller: _scroll,
                        scrollDirection: Axis.horizontal,
                        physics: isTrimming
                            ? const NeverScrollableScrollPhysics()
                            : const ClampingScrollPhysics(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TimeRuler(
                              totalDuration: totalDuration,
                              pixelsPerSecond: pps,
                              leadPadding: halfWidth,
                              fps: fps,
                            ),
                            const SizedBox(height: 10),
                            // Main Video Track
                            RepaintBoundary(
                              child: Padding(
                                padding: EdgeInsets.only(left: halfWidth, right: halfWidth),
                                child: Row(
                                  children: [
                                    for (final clip in clips) ...[
                                      ClipFilmstripTile(
                                        key: ValueKey(clip.id),
                                        clip: clip,
                                        pixelsPerSecond: pps,
                                        selected: clip.id == selectedId,
                                        onTap: () {
                                          Haptics.selection();
                                          ctrl.selectClip(
                                            clip.id == selectedId ? null : clip.id,
                                          );
                                        },
                                        onLongPress: () => _openReorderSheet(context, clips),
                                      ),
                                      const SizedBox(width: 2),
                                    ],
                                    const SizedBox(width: 10),
                                    _AppendClipButton(onTap: widget.onAddMedia),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            // Reserved Audio Track (Phase 2+)
                            Padding(
                              padding: EdgeInsets.only(left: halfWidth),
                              child: const _ReservedTrackLane(
                                icon: Icons.music_note_rounded,
                                label: 'Audio Track',
                                accent: Color(0xFFFF7EB3),
                              ),
                            ),
                            const SizedBox(height: 8),
                            // Reserved Text Track (Phase 2+)
                            Padding(
                              padding: EdgeInsets.only(left: halfWidth),
                              child: const _ReservedTrackLane(
                                icon: Icons.text_fields_rounded,
                                label: 'Text & Captions',
                                accent: Color(0xFFFFD86F),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                // Fixed center playhead line in its own RepaintBoundary.
                Positioned(
                  left: halfWidth - 1,
                  top: 0,
                  bottom: 0,
                  child: const IgnorePointer(
                    child: RepaintBoundary(
                      child: _CenterPlayhead(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CenterPlayhead extends StatelessWidget {
  const _CenterPlayhead();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: AppColors.playhead,
            shape: BoxShape.circle,
          ),
        ),
        Expanded(
          child: Container(
            width: 2,
            decoration: const BoxDecoration(
              color: AppColors.playhead,
              boxShadow: [
                BoxShadow(color: Colors.black54, blurRadius: 4),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AppendClipButton extends StatelessWidget {
  const _AppendClipButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: () {
        Haptics.selection();
        onTap();
      },
      child: Container(
        width: 44,
        height: AppConstants.mainTrackHeight,
        decoration: BoxDecoration(
          color: AppColors.control,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.divider),
        ),
        child: const Icon(Icons.add_rounded, color: AppColors.textPrimary, size: 22),
      ),
    );
  }
}

class _ReservedTrackLane extends StatelessWidget {
  const _ReservedTrackLane({
    required this.icon,
    required this.label,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: AppConstants.overlayTrackHeight,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.divider.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: accent),
          const SizedBox(width: 7),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
          ),
        ],
      ),
    );
  }
}

/// Interactive drag-and-drop clip reorder sheet triggered by long-pressing a
/// clip on the main track.
class _ReorderClipsSheet extends ConsumerWidget {
  const _ReorderClipsSheet({required this.onReorder});

  final void Function(int oldIndex, int newIndex) onReorder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clips = ref.watch(editorControllerProvider.select((s) => s.project.clips));
    return SizedBox(
      height: (clips.length * 64.0 + 24).clamp(160.0, 360.0),
      child: ReorderableListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        itemCount: clips.length,
        onReorderItem: (oldIndex, newIndex) {
          Haptics.selection();
          onReorder(oldIndex, newIndex);
        },
        itemBuilder: (context, i) {
          final clip = clips[i];
          return Container(
            key: ValueKey(clip.id),
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: AppColors.control,
              borderRadius: BorderRadius.circular(12),
            ),
            child: ListTile(
              leading: Icon(
                clip.isVideo ? Icons.movie_rounded : Icons.image_rounded,
                color: AppColors.primary,
              ),
              title: Text(
                'Clip ${i + 1} · ${clip.isVideo ? "Video" : "Photo"}',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              subtitle: Text(
                TimeFormat.compact(clip.duration),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              trailing: const Icon(Icons.drag_handle_rounded, color: AppColors.textSecondary),
            ),
          );
        },
      ),
    );
  }
}
