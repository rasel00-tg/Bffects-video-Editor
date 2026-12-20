import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/studio_icon.dart';
import '../../../shared/widgets/studio_sheet.dart';
import '../../editor/presentation/editor_screen.dart';
import '../application/new_project_flow.dart';
import '../application/projects_controller.dart';
import 'widgets/new_project_card.dart';
import 'widgets/project_tile.dart';
import 'widgets/tool_strip.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    ShaderMask(
                      shaderCallback: (r) => AppColors.accentGradient.createShader(r),
                      child: Text(
                        AppConstants.appName,
                        style: t.headlineSmall?.copyWith(color: Colors.white, letterSpacing: 0.4),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              sliver: SliverToBoxAdapter(
                child: NewProjectCard(onTap: () => NewProjectFlow.start(context, ref)),
              ),
            ),
            const SliverPadding(
              padding: EdgeInsets.only(top: 22),
              sliver: SliverToBoxAdapter(child: ToolStrip()),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 10),
              sliver: SliverToBoxAdapter(child: _ProjectsHeader(textTheme: t)),
            ),
            const _ProjectsSliver(),
            const SliverToBoxAdapter(child: SizedBox(height: 40)),
          ],
        ),
      ),
    );
  }
}

class _ProjectsHeader extends ConsumerWidget {
  const _ProjectsHeader({required this.textTheme});

  final TextTheme textTheme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(projectsProvider.select((s) => s.value?.length ?? 0));
    return Row(
      children: [
        Text('My Projects', style: textTheme.titleLarge),
        const SizedBox(width: 8),
        if (count > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.control,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text('$count', style: textTheme.labelMedium),
          ),
      ],
    );
  }
}

class _ProjectsSliver extends ConsumerWidget {
  const _ProjectsSliver();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(projectsProvider);
    return projects.when(
      skipLoadingOnReload: true,
      loading: () => const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.only(top: 40),
          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
        ),
      ),
      error: (e, _) => SliverToBoxAdapter(
        child: EmptyState(
          icon: const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.danger),
          title: 'Could not load your drafts',
          message: '$e',
        ),
      ),
      data: (list) {
        if (list.isEmpty) {
          return SliverToBoxAdapter(
            child: EmptyState(
              icon: const StudioIcon(AppIcons.newProject, size: 64),
              title: 'No projects yet',
              message: 'Tap “New Project” to pick videos or photos and start creating. '
                  'Your drafts are saved automatically on this device.',
            ),
          );
        }
        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverList.separated(
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final doc = list[i];
              return ProjectTile(
                key: ValueKey(doc.id),
                project: doc,
                onOpen: () => EditorScreen.open(context, initial: doc),
              );
            },
          ),
        );
      },
    );
  }
}
