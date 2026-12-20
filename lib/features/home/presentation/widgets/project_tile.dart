import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/utils/time_format.dart';
import '../../../../shared/widgets/buttons.dart';
import '../../../../shared/widgets/studio_icon.dart';
import '../../../../shared/widgets/studio_sheet.dart';
import '../../../editor/domain/project_models.dart';
import '../../application/projects_controller.dart';

class ProjectTile extends ConsumerWidget {
  const ProjectTile({super.key, required this.project, required this.onOpen});

  final ProjectDocument project;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final dims = project.dimensions;
    return RepaintBoundary(
      child: Pressable(
        onTap: onOpen,
        onLongPress: () => _showActions(context, ref),
        pressedScale: 0.98,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.divider),
            boxShadow: const [
              BoxShadow(color: Color(0x0D000000), blurRadius: 12, offset: Offset(0, 4)),
            ],
          ),
        child: Row(
          children: [
            _Cover(project: project),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    project.name,
                    style: t.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${TimeFormat.clock(project.duration)}  ·  ${project.resolution.label} '
                    '(${dims.width}×${dims.height})  ·  ${project.aspectRatio.label}',
                    style: t.bodySmall?.copyWith(color: AppColors.textSecondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Edited ${TimeFormat.relativeDate(project.updatedAt)}',
                    style: t.bodySmall,
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.more_vert_rounded, color: AppColors.textSecondary),
              onPressed: () => _showActions(context, ref),
            ),
          ],
        ),
      ),
    ),
    );
  }

  void _showActions(BuildContext context, WidgetRef ref) {
    Haptics.light();
    final controller = ref.read(projectsProvider.notifier);
    showStudioSheet<void>(
      context,
      title: project.name,
      builder: (sheetCtx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetAction(
            icon: Icons.drive_file_rename_outline_rounded,
            label: 'Rename',
            onTap: () async {
              Navigator.pop(sheetCtx);
              final name = await _askName(context, project.name);
              if (name != null) await controller.rename(project, name);
            },
          ),
          SheetAction(
            icon: Icons.copy_all_rounded,
            label: 'Duplicate',
            onTap: () {
              Navigator.pop(sheetCtx);
              controller.duplicate(project);
            },
          ),
          SheetAction(
            icon: Icons.delete_outline_rounded,
            label: 'Delete',
            destructive: true,
            onTap: () async {
              Navigator.pop(sheetCtx);
              final ok = await _confirmDelete(context);
              if (ok) await controller.delete(project);
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Future<String?> _askName(BuildContext context, String current) {
    return showDialog<String>(
      context: context,
      builder: (ctx) => _RenameDialog(initial: current),
    );
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete project?'),
        content: Text('“${project.name}” will be permanently removed. '
            'Your original media in the gallery is not affected.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initial});

  final String initial;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _ctrl = TextEditingController(text: widget.initial)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.initial.length);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _ctrl.text.trim();
    Navigator.pop(context, v.isEmpty ? null : v);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Rename project'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        maxLength: 60,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.project});

  final ProjectDocument project;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    String? path = project.coverPath;
    if (path == null && project.clips.isNotEmpty && project.clips.first.isImage) {
      path = project.clips.first.path;
    }
    const fallback = ColoredBox(
      color: AppColors.control,
      child: Center(child: StudioIcon(AppIcons.videos, size: 30)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 72,
        height: 72,
        child: path == null
            ? fallback
            : Image.file(
                File(path),
                fit: BoxFit.cover,
                cacheWidth: (72 * dpr).round(),
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}
