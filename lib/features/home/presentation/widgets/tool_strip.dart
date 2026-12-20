import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../shared/widgets/buttons.dart';
import '../../../../shared/widgets/studio_icon.dart';
import '../../../media_picker/application/media_picker_controller.dart';
import '../../application/new_project_flow.dart';

/// Declarative entry for the quick-access strip. Future tools register a new
/// [HomeToolSlot] here without touching the strip widget.
@immutable
class HomeToolSlot {
  const HomeToolSlot({required this.label, required this.icon, required this.onTap});

  final String label;
  final StudioIconSpec icon;
  final void Function(BuildContext context, WidgetRef ref) onTap;
}

final homeToolSlots = <HomeToolSlot>[
  HomeToolSlot(
    label: 'Videos',
    icon: AppIcons.videos,
    onTap: (c, r) => NewProjectFlow.start(c, r, tab: MediaPickerTab.videos),
  ),
  HomeToolSlot(
    label: 'Photos',
    icon: AppIcons.photos,
    onTap: (c, r) => NewProjectFlow.start(c, r, tab: MediaPickerTab.photos),
  ),
  HomeToolSlot(
    label: '9:16 Vertical',
    icon: AppIcons.portrait,
    onTap: (c, r) => NewProjectFlow.start(c, r, ratio: CanvasAspectRatio.portrait9x16),
  ),
  HomeToolSlot(
    label: '16:9 Wide',
    icon: AppIcons.landscape,
    onTap: (c, r) => NewProjectFlow.start(c, r, ratio: CanvasAspectRatio.landscape16x9),
  ),
  HomeToolSlot(
    label: '1:1 Square',
    icon: AppIcons.ratio,
    onTap: (c, r) => NewProjectFlow.start(c, r, ratio: CanvasAspectRatio.square1x1),
  ),
];

class ToolStrip extends ConsumerWidget {
  const ToolStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    return RepaintBoundary(
      child: SizedBox(
        height: 86,
        child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: homeToolSlots.length,
        separatorBuilder: (_, _) => const SizedBox(width: 18),
        itemBuilder: (context, i) {
          final slot = homeToolSlots[i];
          return Pressable(
            onTap: () => slot.onTap(context, ref),
            child: SizedBox(
              width: 68,
              child: Column(
                children: [
                  StudioIcon(slot.icon, size: 52),
                  const SizedBox(height: 8),
                  Text(
                    slot.label,
                    style: t.labelSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
    );
  }
}
