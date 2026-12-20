import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../shared/widgets/buttons.dart';
import '../../../../shared/widgets/studio_sheet.dart';
import '../../application/editor_controller.dart';

class EditorTopBar extends ConsumerWidget {
  const EditorTopBar({
    super.key,
    required this.onClose,
    required this.onExport,
  });

  final VoidCallback onClose;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resolution = ref.watch(editorControllerProvider.select((s) => s.project.resolution));
    final fps = ref.watch(editorControllerProvider.select((s) => s.project.fps));
    final hasClips = ref.watch(editorControllerProvider.select((s) => s.project.clips.isNotEmpty));

    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: 52,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              RoundIconButton(
                icon: Icons.close_rounded,
                tooltip: 'Save & close',
                onPressed: onClose,
              ),
              const Spacer(),
              Pressable(
                onTap: () => _openQualitySheet(context, ref),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: AppColors.control,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${resolution.label} · ${fps.value}fps',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.keyboard_arrow_down_rounded,
                          size: 16, color: AppColors.textSecondary),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              AccentButton(
                label: 'Export',
                compact: true,
                icon: Icons.arrow_upward_rounded,
                onPressed: hasClips ? onExport : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openQualitySheet(BuildContext context, WidgetRef ref) {
    Haptics.selection();
    showStudioSheet<void>(
      context,
      title: 'Export Settings',
      builder: (sheetCtx) => Consumer(
        builder: (context, ref, _) {
          final res = ref.watch(editorControllerProvider.select((s) => s.project.resolution));
          final fps = ref.watch(editorControllerProvider.select((s) => s.project.fps));
          final ctrl = ref.read(editorControllerProvider.notifier);
          final t = Theme.of(context).textTheme;

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Resolution', style: t.titleSmall?.copyWith(color: AppColors.textSecondary)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (final r in ExportResolution.values) ...[
                      Expanded(
                        child: _OptionPill(
                          label: r.label,
                          selected: res == r,
                          onTap: () {
                            Haptics.selection();
                            ctrl.setResolution(r);
                          },
                        ),
                      ),
                      if (r != ExportResolution.values.last) const SizedBox(width: 10),
                    ],
                  ],
                ),
                const SizedBox(height: 20),
                Text('Frame Rate', style: t.titleSmall?.copyWith(color: AppColors.textSecondary)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (final f in ExportFps.values) ...[
                      Expanded(
                        child: _OptionPill(
                          label: f.label,
                          selected: fps == f,
                          onTap: () {
                            Haptics.selection();
                            ctrl.setFps(f);
                          },
                        ),
                      ),
                      if (f != ExportFps.values.last) const SizedBox(width: 10),
                    ],
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _OptionPill extends StatelessWidget {
  const _OptionPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.primary.withValues(alpha: 0.16) : AppColors.control,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primary : Colors.transparent,
            width: 1.4,
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: selected ? AppColors.primary : AppColors.textPrimary,
              ),
        ),
      ),
    );
  }
}
