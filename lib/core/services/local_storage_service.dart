import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

import '../utils/isolate_tasks.dart';

/// Thin local persistence layer over Hive.
///
/// Documents are stored as JSON strings so no generated adapters are needed
/// and the schema can evolve via a version field. Encoding / decoding runs on
/// background isolates.
class LocalStorageService {
  Future<void>? _init;
  final Map<String, Future<JsonCollection>> _collections = {};

  Future<void> ensureInitialized() => _init ??= Hive.initFlutter('bffects_store');

  Future<JsonCollection> collection(String name) {
    return _collections[name] ??= () async {
      await ensureInitialized();
      final box = await Hive.openBox<String>(name);
      return JsonCollection._(box);
    }();
  }
}

class JsonCollection {
  JsonCollection._(this._box);

  final Box<String> _box;

  Future<List<Map<String, dynamic>>> readAll() =>
      IsolateTasks.decodeJsonList(_box.values.toList(growable: false));

  Future<Map<String, dynamic>?> read(String key) async {
    final raw = _box.get(key);
    if (raw == null) return null;
    final decoded = await IsolateTasks.decodeJsonList([raw]);
    return decoded.isEmpty ? null : decoded.first;
  }

  Future<void> write(String key, Map<String, dynamic> json) async {
    final encoded = await IsolateTasks.encodeJson(json);
    await _box.put(key, encoded);
  }

  Future<void> delete(String key) => _box.delete(key);

  /// Emits whenever any entry changes.
  Stream<void> get changes => _box.watch().map((_) {});
}

final localStorageServiceProvider = Provider<LocalStorageService>((ref) => LocalStorageService());
