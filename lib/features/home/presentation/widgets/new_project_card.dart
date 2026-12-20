import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/buttons.dart';
import '../../../../shared/widgets/studio_icon.dart';

/// Prominent hero card that starts the new-project flow.
class NewProjectCard extends StatelessWidget {
  const NewProjectCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return RepaintBoundary(
      child: Pressable(
        onTap: onTap,
        pressedScale: 0.97,
        child: Container(
        height: 132,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: AppColors.accentGradient,
          boxShadow: const [
            BoxShadow(color: Color(0x3300B4E6), blurRadius: 24, offset: Offset(0, 10)),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        child: Row(
          children: [
            const StudioIcon(AppIcons.newProject, size: 64),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('New Project', style: t.headlineSmall?.copyWith(color: Colors.white)),
                  const SizedBox(height: 4),
                  Text(
                    'Pick videos & photos to start editing',
                    style: t.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.9)),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Colors.white),
          ],
        ),
      ),
    ),
    );
  }
}
