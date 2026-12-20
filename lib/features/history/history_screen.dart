import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/studio_icon.dart';
import '../../shared/widgets/studio_sheet.dart';
import '../editor/presentation/editor_screen.dart';
import '../home/application/projects_controller.dart';
import '../home/presentation/widgets/project_tile.dart';

/// Isolated History tab — displays real locally saved projects from Hive local
/// storage, or a clean empty state when none exist (zero dummy records).
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final projects = ref.watch(projectsProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
              sliver: SliverToBoxAdapter(
                child: Text('History', style: t.headlineSmall),
              ),
            ),
            projects.when(
              skipLoadingOnReload: true,
              loading: () => const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              ),
              error: (e, _) => SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: EmptyState(
                    icon: const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.danger),
                    title: 'Could not load history',
                    message: '$e',
                  ),
                ),
              ),
              data: (list) {
                if (list.isEmpty) {
                  return const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: EmptyState(
                        icon: StudioIcon(AppIcons.videos, size: 64),
                        title: 'No recent activity',
                        message: 'Your saved drafts and edited projects will appear here.',
                      ),
                    ),
                  );
                }
                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  sliver: SliverList.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final doc = list[i];
                      return ProjectTile(
                        key: ValueKey('history_${doc.id}'),
                        project: doc,
                        onOpen: () => EditorScreen.open(context, initial: doc),
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
