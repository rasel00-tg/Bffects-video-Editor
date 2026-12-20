import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/id_generator.dart';
import '../../editor/domain/project_models.dart';
import '../../editor/presentation/editor_screen.dart';
import '../../media_picker/application/media_picker_controller.dart';
import '../../media_picker/presentation/media_picker_screen.dart';
import '../data/project_repository.dart';

/// Shared "pick media → create draft → open editor" flow used by the hero
/// card and the quick-access tool strip.
abstract final class NewProjectFlow {
  static Future<void> start(
    BuildContext context,
    WidgetRef ref, {
    MediaPickerTab tab = MediaPickerTab.all,
    CanvasAspectRatio? ratio,
  }) async {
    final clips = await MediaPickerScreen.open(context, initialTab: tab);
    if (clips == null || clips.isEmpty || !context.mounted) return;
    final doc = create(clips, ratio: ratio);
    await ref.read(projectRepositoryProvider).save(doc);
    if (!context.mounted) return;
    await EditorScreen.open(context, initial: doc);
  }

  static ProjectDocument create(List<MediaClip> clips, {CanvasAspectRatio? ratio}) {
    final now = DateTime.now();
    final first = clips.first;
    final autoRatio = first.width > first.height
        ? CanvasAspectRatio.landscape16x9
        : CanvasAspectRatio.portrait9x16;
    return ProjectDocument(
      id: IdGenerator.next(),
      name: _defaultName(now),
      createdAt: now,
      updatedAt: now,
      aspectRatio: ratio ?? autoRatio,
      clips: clips,
    );
  }

  static String _defaultName(DateTime t) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    return 'Project ${t.day} ${months[t.month - 1]} $hh:$mm';
  }
}
