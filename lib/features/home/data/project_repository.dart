import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/local_storage_service.dart';
import '../../../core/utils/id_generator.dart';
import '../../editor/domain/project_models.dart';

/// Persists drafts locally. All JSON work happens on background isolates via
/// [JsonCollection].
class ProjectRepository {
  ProjectRepository(this._storage);

  final LocalStorageService _storage;

  Future<JsonCollection> get _col => _storage.collection(AppConstants.projectsBox);

  Future<List<ProjectDocument>> loadAll() async {
    final col = await _col;
    final raw = await col.readAll();
    final docs = <ProjectDocument>[];
    for (final j in raw) {
      try {
        docs.add(ProjectDocument.fromJson(j));
      } catch (_) {
        // Skip unreadable drafts instead of failing the whole dashboard.
      }
    }
    docs.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return docs;
  }

  Future<ProjectDocument?> load(String id) async {
    final j = await (await _col).read(id);
    if (j == null) return null;
    try {
      return ProjectDocument.fromJson(j);
    } catch (_) {
      return null;
    }
  }

  Future<void> save(ProjectDocument doc) async => (await _col).write(doc.id, doc.toJson());

  Future<void> delete(String id) async => (await _col).delete(id);

  Future<ProjectDocument> duplicate(ProjectDocument doc) async {
    final now = DateTime.now();
    final copy = doc.copyWith(
      id: IdGenerator.next(),
      name: '${doc.name} copy',
      createdAt: now,
      updatedAt: now,
      clips: [for (final c in doc.clips) c.copyWith(id: IdGenerator.next())],
    );
    await save(copy);
    return copy;
  }

  Future<void> rename(ProjectDocument doc, String name) =>
      save(doc.copyWith(name: name, updatedAt: DateTime.now()));

  Future<Stream<void>> changes() async => (await _col).changes;
}

final projectRepositoryProvider = Provider<ProjectRepository>(
  (ref) => ProjectRepository(ref.watch(localStorageServiceProvider)),
);
