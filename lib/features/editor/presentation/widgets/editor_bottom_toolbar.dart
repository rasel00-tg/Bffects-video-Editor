import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../shared/widgets/buttons.dart';
import '../../../../shared/widgets/studio_icon.dart';
import '../../../../shared/widgets/studio_sheet.dart';
import '../../application/editor_controller.dart';
import '../../domain/project_models.dart';

/// CapCut-style context-aware bottom toolbar.
///
/// - Root bar: `Edit`, `Canvas`, and isolated module entry points for
///   `Audio`, `Text`, `Filters`, `Effects` ready for future phases.
/// - `Edit` sub-menu: `Split`, `Trim`, `Speed`, `Volume`, `Delete`.
/// - `Canvas` sub-menu: Aspect ratio & Background blur/color.
class EditorBottomToolbar extends ConsumerWidget {
  const EditorBottomToolbar({
    super.key,
    required this.onShowTrimHint,
  });

  final VoidCallback onShowTrimHint;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(editorControllerProvider.select((s) => s.toolbarMode));

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.divider, width: 0.8)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 82,
          child: switch (mode) {
            EditorToolbarMode.root => const _RootToolbar(),
            EditorToolbarMode.edit => _EditSubToolbar(onShowTrimHint: onShowTrimHint),
            EditorToolbarMode.canvas => const _CanvasSubToolbar(),
          },
        ),
      ),
    );
  }
}

class _RootToolbar extends ConsumerWidget {
  const _RootToolbar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(editorControllerProvider.notifier);
    final hasClips = ref.watch(editorControllerProvider.select((s) => s.project.clips.isNotEmpty));

    final items = <_ToolAction>[
      _ToolAction(
        label: 'Edit',
        icon: AppIcons.edit,
        enabled: hasClips,
        onTap: () => ctrl.setToolbarMode(EditorToolbarMode.edit),
      ),
      _ToolAction(
        label: 'Canvas',
        icon: AppIcons.canvas,
        onTap: () => ctrl.setToolbarMode(EditorToolbarMode.canvas),
      ),
      _ToolAction(
        label: 'Audio',
        icon: AppIcons.audio,
        onTap: () => _openModulePlaceholder(
          context,
          title: 'Audio Studio',
          icon: AppIcons.audio,
          description: 'Music, voiceovers, and sound effects are ready to plug into the '
              'dedicated Audio track in the next phase.',
        ),
      ),
      _ToolAction(
        label: 'Text',
        icon: AppIcons.text,
        onTap: () => _openModulePlaceholder(
          context,
          title: 'Text & Captions',
          icon: AppIcons.text,
          description: 'Styled titles and Bengali/English typography overlays are wired to '
              'the dedicated Text track for the next phase.',
        ),
      ),
      _ToolAction(
        label: 'Filters',
        icon: AppIcons.filters,
        onTap: () => _openModulePlaceholder(
          context,
          title: 'Color Filters',
          icon: AppIcons.filters,
          description: 'LUTs and real-time color grading will connect cleanly as an isolated '
              'filter module.',
        ),
      ),
      _ToolAction(
        label: 'Effects',
        icon: AppIcons.effects,
        onTap: () => _openModulePlaceholder(
          context,
          title: 'Visual Effects',
          icon: AppIcons.effects,
          description: 'Shader-based transitions and video effects will mount here as a '
              'standalone module.',
        ),
      ),
    ];

    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(width: 14),
      itemBuilder: (context, i) => _ToolButton(action: items[i]),
    );
  }

  void _openModulePlaceholder(
    BuildContext context, {
    required String title,
    required StudioIconSpec icon,
    required String description,
  }) {
    Haptics.selection();
    showStudioSheet<void>(
      context,
      builder: (_) => EmptyState(
        icon: StudioIcon(icon, size: 56),
        title: title,
        message: description,
      ),
    );
  }
}

class _EditSubToolbar extends ConsumerWidget {
  const _EditSubToolbar({required this.onShowTrimHint});

  final VoidCallback onShowTrimHint;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(editorControllerProvider.notifier);
    final selected = ref.watch(editorControllerProvider.select((s) => s.selectedClip));

    final items = <_ToolAction>[
      _ToolAction(
        label: 'Split',
        icon: AppIcons.split,
        enabled: selected != null,
        onTap: () {
          final ok = ctrl.splitAtPlayhead();
          if (ok) {
            Haptics.medium();
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Move the playhead inside the clip to split it.'),
                duration: Duration(seconds: 2),
              ),
            );
          }
        },
      ),
      _ToolAction(
        label: 'Trim',
        icon: AppIcons.trim,
        enabled: selected != null,
        onTap: () {
          Haptics.selection();
          onShowTrimHint();
        },
      ),
      _ToolAction(
        label: selected != null && selected.speed != 1.0
            ? '${selected.speed.toStringAsFixed(1)}x'
            : 'Speed',
        icon: AppIcons.speed,
        enabled: selected != null && selected.isVideo,
        onTap: () {
          if (selected != null) _openSpeedSheet(context, ref, selected.id);
        },
      ),
      _ToolAction(
        label: selected != null && selected.muted
            ? 'Muted'
            : selected != null && selected.volume != 1.0
                ? '${(selected.volume * 100).round()}%'
                : 'Volume',
        icon: AppIcons.volume,
        enabled: selected != null && selected.isVideo,
        onTap: () {
          if (selected != null) _openVolumeSheet(context, ref, selected.id);
        },
      ),
      _ToolAction(
        label: 'Delete',
        icon: AppIcons.delete,
        enabled: selected != null,
        onTap: () {
          if (selected == null) return;
          Haptics.medium();
          ctrl.deleteClip(selected.id);
        },
      ),
    ];

    return Row(
      children: [
        _BackSlot(onTap: ctrl.exitSubmenu),
        Expanded(
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(right: 14),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (context, i) => _ToolButton(action: items[i]),
          ),
        ),
      ],
    );
  }

  void _openSpeedSheet(BuildContext context, WidgetRef ref, String clipId) {
    Haptics.selection();
    showStudioSheet<void>(
      context,
      title: 'Playback Speed',
      builder: (_) => Consumer(
        builder: (context, ref, _) {
          final clip = ref.watch(
            editorControllerProvider.select(
              (s) => s.project.clips.where((c) => c.id == clipId).firstOrNull,
            ),
          );
          if (clip == null) return const SizedBox.shrink();
          final ctrl = ref.read(editorControllerProvider.notifier);
          const presets = [0.5, 1.0, 1.5, 2.0, 3.0, 4.0];

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${clip.speed.toStringAsFixed(2)}x',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: AppColors.primary,
                      ),
                ),
                Slider(
                  value: clip.speed,
                  min: AppConstants.minSpeed,
                  max: AppConstants.maxSpeed,
                  divisions: 35,
                  label: '${clip.speed.toStringAsFixed(1)}x',
                  onChanged: (v) => ctrl.setClipSpeed(clipId, double.parse(v.toStringAsFixed(2))),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in presets)
                      ChoiceChip(
                        label: Text('${p}x'),
                        selected: (clip.speed - p).abs() < 0.05,
                        selectedColor: AppColors.primary.withValues(alpha: 0.2),
                        backgroundColor: AppColors.control,
                        side: BorderSide(
                          color: (clip.speed - p).abs() < 0.05
                              ? AppColors.primary
                              : Colors.transparent,
                        ),
                        onSelected: (_) {
                          Haptics.selection();
                          ctrl.setClipSpeed(clipId, p);
                        },
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _openVolumeSheet(BuildContext context, WidgetRef ref, String clipId) {
    Haptics.selection();
    showStudioSheet<void>(
      context,
      title: 'Clip Volume',
      builder: (_) => Consumer(
        builder: (context, ref, _) {
          final clip = ref.watch(
            editorControllerProvider.select(
              (s) => s.project.clips.where((c) => c.id == clipId).firstOrNull,
            ),
          );
          if (clip == null) return const SizedBox.shrink();
          final ctrl = ref.read(editorControllerProvider.notifier);
          final pct = clip.muted ? 0 : (clip.volume * 100).round();

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      clip.muted ? 'Muted (0%)' : '$pct%',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            color: clip.muted ? AppColors.textMuted : AppColors.primary,
                          ),
                    ),
                    TextButton.icon(
                      icon: Icon(
                        clip.muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                        size: 18,
                      ),
                      label: Text(clip.muted ? 'Unmute' : 'Mute'),
                      onPressed: () {
                        Haptics.selection();
                        ctrl.toggleMute(clipId);
                      },
                    ),
                  ],
                ),
                Slider(
                  value: clip.muted ? 0.0 : clip.volume,
                  min: 0.0,
                  max: AppConstants.maxVolume,
                  divisions: 40,
                  label: '$pct%',
                  onChanged: (v) => ctrl.setClipVolume(clipId, v, muted: v == 0),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CanvasSubToolbar extends ConsumerWidget {
  const _CanvasSubToolbar();

  static const _swatches = <int>[
    0xFF000000,
    0xFF14141C,
    0xFF1E293B,
    0xFF3B1D5E,
    0xFF0F3D3E,
    0xFFF4F4F8,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(editorControllerProvider.notifier);
    final ratio = ref.watch(editorControllerProvider.select((s) => s.project.aspectRatio));
    final bg = ref.watch(editorControllerProvider.select((s) => s.project.background));

    return Row(
      children: [
        _BackSlot(onTap: ctrl.exitSubmenu),
        Expanded(
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(right: 16),
            children: [
              for (final r in CanvasAspectRatio.values)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Center(
                    child: _RatioChip(
                      label: r.label,
                      selected: ratio == r,
                      onTap: () {
                        Haptics.selection();
                        ctrl.setAspectRatio(r);
                      },
                    ),
                  ),
                ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 20),
                child: VerticalDivider(width: 1, color: AppColors.divider),
              ),
              Center(
                child: _RatioChip(
                  label: 'Blur',
                  icon: Icons.blur_on_rounded,
                  selected: bg.type == CanvasBackgroundType.blur,
                  onTap: () {
                    Haptics.selection();
                    ctrl.setBackground(const CanvasBackground(type: CanvasBackgroundType.blur));
                  },
                ),
              ),
              const SizedBox(width: 10),
              for (final hex in _swatches)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Center(
                    child: GestureDetector(
                      onTap: () {
                        Haptics.selection();
                        ctrl.setBackground(
                          CanvasBackground(type: CanvasBackgroundType.color, color: hex),
                        );
                      },
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: Color(hex),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: bg.type == CanvasBackgroundType.color && bg.color == hex
                                ? AppColors.primary
                                : AppColors.divider,
                            width: bg.type == CanvasBackgroundType.color && bg.color == hex ? 2.2 : 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RatioChip extends StatelessWidget {
  const _RatioChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary.withValues(alpha: 0.18) : AppColors.control,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? AppColors.primary : Colors.transparent, width: 1.2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15, color: selected ? AppColors.primary : AppColors.textPrimary),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: selected ? AppColors.primary : AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackSlot extends StatelessWidget {
  const _BackSlot({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 10, right: 8),
      child: RoundIconButton(
        icon: Icons.chevron_left_rounded,
        tooltip: 'Back',
        size: 38,
        onPressed: () {
          Haptics.selection();
          onTap();
        },
      ),
    );
  }
}

class _ToolAction {
  const _ToolAction({
    required this.label,
    required this.icon,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final StudioIconSpec icon;
  final VoidCallback onTap;
  final bool enabled;
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({required this.action});

  final _ToolAction action;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: action.enabled ? action.onTap : null,
      child: SizedBox(
        width: 56,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            StudioIcon(action.icon, size: 38, enabled: action.enabled),
            const SizedBox(height: 6),
            Text(
              action.label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: action.enabled ? AppColors.textPrimary : AppColors.textMuted,
                  ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
