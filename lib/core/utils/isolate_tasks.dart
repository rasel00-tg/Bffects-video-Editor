import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

/// Background-isolate helpers. Anything that touches the file system in bulk
/// or parses non-trivial payloads goes through here so the UI isolate only
/// ever schedules work and receives results.
abstract final class IsolateTasks {
  /// Decodes a batch of JSON documents off the UI isolate.
  static Future<List<Map<String, dynamic>>> decodeJsonList(List<String> raw) {
    if (raw.isEmpty) return SynchronousFuture(const []);
    return compute(_decodeJsonList, raw, debugLabel: 'decodeJsonList');
  }

  static Future<String> encodeJson(Map<String, dynamic> json) =>
      compute(_encodeJson, json, debugLabel: 'encodeJson');

  /// Lists frame files in [dirPath], sorted by name. Returns an empty list if
  /// the directory does not exist.
  static Future<List<String>> listSortedFiles(String dirPath, String extension) =>
      Isolate.run(() => _listSortedFiles(dirPath, extension), debugName: 'listFiles');

  /// Trims a cache directory down to [maxBytes] by deleting the least recently
  /// modified sub-directories first.
  static Future<void> pruneDirectory(String rootPath, int maxBytes) =>
      Isolate.run(() => _prune(rootPath, maxBytes), debugName: 'pruneCache');

  /// Recursively deletes [paths]; missing entries are ignored.
  static Future<void> deletePaths(List<String> paths) {
    if (paths.isEmpty) return Future.value();
    return Isolate.run(() => _delete(paths), debugName: 'deletePaths');
  }
}

List<Map<String, dynamic>> _decodeJsonList(List<String> raw) {
  final out = <Map<String, dynamic>>[];
  for (final s in raw) {
    try {
      final decoded = jsonDecode(s);
      if (decoded is Map<String, dynamic>) out.add(decoded);
    } catch (_) {
      // Corrupt entries are skipped rather than crashing the dashboard.
    }
  }
  return out;
}

String _encodeJson(Map<String, dynamic> json) => jsonEncode(json);

List<String> _listSortedFiles(String dirPath, String extension) {
  final dir = Directory(dirPath);
  if (!dir.existsSync()) return const [];
  final files = dir
      .listSync(followLinks: false)
      .whereType<File>()
      .map((f) => f.path)
      .where((p) => p.endsWith(extension))
      .toList()
    ..sort();
  return files;
}

void _prune(String rootPath, int maxBytes) {
  final root = Directory(rootPath);
  if (!root.existsSync()) return;
  final entries = <(Directory, int, DateTime)>[];
  var total = 0;
  for (final entity in root.listSync(followLinks: false)) {
    if (entity is! Directory) continue;
    var size = 0;
    var newest = DateTime.fromMillisecondsSinceEpoch(0);
    for (final f in entity.listSync(recursive: true, followLinks: false)) {
      if (f is File) {
        final stat = f.statSync();
        size += stat.size;
        if (stat.modified.isAfter(newest)) newest = stat.modified;
      }
    }
    total += size;
    entries.add((entity, size, newest));
  }
  if (total <= maxBytes) return;
  entries.sort((a, b) => a.$3.compareTo(b.$3));
  for (final e in entries) {
    if (total <= maxBytes) break;
    try {
      e.$1.deleteSync(recursive: true);
      total -= e.$2;
    } catch (_) {}
  }
}

void _delete(List<String> paths) {
  for (final p in paths) {
    try {
      final type = FileSystemEntity.typeSync(p, followLinks: false);
      if (type == FileSystemEntityType.directory) {
        Directory(p).deleteSync(recursive: true);
      } else if (type != FileSystemEntityType.notFound) {
        File(p).deleteSync();
      }
    } catch (_) {}
  }
}
