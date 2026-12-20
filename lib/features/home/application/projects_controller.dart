import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../editor/domain/project_models.dart';
import '../data/project_repository.dart';

/// Dashboard draft list. Reloads automatically whenever the store changes
/// (editor auto-save, rename, duplicate, delete), debounced to one reload per
/// burst of writes.
class ProjectsController extends AsyncNotifier<List<ProjectDocument>> {
  StreamSubscription<void>? _sub;
  Timer? _debounce;

  @override
  Future<List<ProjectDocument>> build() async {
    final repo = ref.watch(projectRepositoryProvider);
    ref.onDispose(() {
      _sub?.cancel();
      _debounce?.cancel();
    });
    final changes = await repo.changes();
    _sub = changes.listen((_) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 250), _reload);
    });
    return repo.loadAll();
  }

  Future<void> _reload() async {
    final next = await AsyncValue.guard(ref.read(projectRepositoryProvider).loadAll);
    if (ref.mounted) state = next;
  }

  Future<void> rename(ProjectDocument doc, String name) =>
      ref.read(projectRepositoryProvider).rename(doc, name);

  Future<void> duplicate(ProjectDocument doc) =>
      ref.read(projectRepositoryProvider).duplicate(doc);

  Future<void> delete(ProjectDocument doc) async {
    // Optimistic removal keeps the list animation instant.
    final current = state.value;
    if (current != null) {
      state = AsyncData([for (final d in current) if (d.id != doc.id) d]);
    }
    await ref.read(projectRepositoryProvider).delete(doc.id);
  }
}

final projectsProvider =
    AsyncNotifierProvider<ProjectsController, List<ProjectDocument>>(ProjectsController.new);
