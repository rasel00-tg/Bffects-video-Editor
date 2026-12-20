import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_manager/photo_manager.dart';

import '../constants/app_constants.dart';

/// Byte-budgeted LRU cache of encoded gallery thumbnails for the media picker.
///
/// Keeps grid scrolling at frame rate: once a cell has been seen its bytes are
/// served synchronously, and concurrent requests for the same asset share a
/// single platform call.
class GalleryThumbnailCache {
  GalleryThumbnailCache({this.maxBytes = 48 * 1024 * 1024});

  final int maxBytes;
  final LinkedHashMap<String, Uint8List> _entries = LinkedHashMap();
  final Map<String, Future<Uint8List?>> _inFlight = {};
  int _bytes = 0;

  Uint8List? peek(String id) {
    final v = _entries.remove(id);
    if (v != null) _entries[id] = v;
    return v;
  }

  Future<Uint8List?> load(AssetEntity asset, {int size = 240}) {
    final hit = peek(asset.id);
    if (hit != null) return SynchronousFuture(hit);
    return _inFlight[asset.id] ??= asset
        .thumbnailDataWithSize(ThumbnailSize.square(size), quality: 80)
        .then((bytes) {
          if (bytes != null) _put(asset.id, bytes);
          return bytes;
        })
        .whenComplete(() => _inFlight.remove(asset.id));
  }

  void _put(String id, Uint8List bytes) {
    final old = _entries.remove(id);
    if (old != null) _bytes -= old.lengthInBytes;
    _entries[id] = bytes;
    _bytes += bytes.lengthInBytes;
    while (_bytes > maxBytes && _entries.isNotEmpty) {
      final first = _entries.keys.first;
      _bytes -= _entries.remove(first)!.lengthInBytes;
    }
  }

  void clear() {
    _entries.clear();
    _bytes = 0;
  }
}

/// LRU cache of decoded filmstrip frames (GPU-ready [ui.Image]s).
///
/// Painters read frames synchronously via [peek] during paint and never retain
/// them, so evicted images can be disposed immediately. The cache is a
/// [Listenable]: painters pass it as `repaint` and are redrawn once per frame
/// when new images finish decoding.
class FrameImageCache extends ChangeNotifier {
  FrameImageCache({this.capacity = AppConstants.memoryImageCacheEntries});

  final int capacity;
  final LinkedHashMap<String, ui.Image> _images = LinkedHashMap();
  final Set<String> _loading = {};
  final Set<String> _failed = {};
  bool _notifyScheduled = false;
  bool _disposed = false;

  /// Returns the decoded frame or `null`, scheduling a decode on miss.
  ui.Image? peek(String path, {int targetHeight = AppConstants.filmstripFrameHeight}) {
    final img = _images.remove(path);
    if (img != null) {
      _images[path] = img;
      return img;
    }
    if (!_loading.contains(path) && !_failed.contains(path)) {
      _decode(path, targetHeight);
    }
    return null;
  }

  Future<void> _decode(String path, int targetHeight) async {
    _loading.add(path);
    try {
      // File read happens on the IO thread; decode happens on the engine's
      // image-decoding threads — the UI isolate is never blocked.
      final bytes = await File(path).readAsBytes();
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      final codec = await descriptor.instantiateCodec(
        targetHeight: descriptor.height > targetHeight ? targetHeight : null,
      );
      final frame = await codec.getNextFrame();
      codec.dispose();
      descriptor.dispose();
      buffer.dispose();
      if (_disposed) {
        frame.image.dispose();
        return;
      }
      _images[path] = frame.image;
      _evict();
      _scheduleNotify();
    } catch (_) {
      _failed.add(path);
    } finally {
      _loading.remove(path);
    }
  }

  void _evict() {
    while (_images.length > capacity) {
      final key = _images.keys.first;
      _images.remove(key)?.dispose();
    }
  }

  void _scheduleNotify() {
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      _notifyScheduled = false;
      if (!_disposed) notifyListeners();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  /// Drops every frame whose path starts with [prefix] (e.g. a clip's cache dir).
  void evictPrefix(String prefix) {
    final keys = _images.keys.where((k) => k.startsWith(prefix)).toList();
    for (final k in keys) {
      _images.remove(k)?.dispose();
    }
  }

  void clear() {
    for (final img in _images.values) {
      img.dispose();
    }
    _images.clear();
    _failed.clear();
  }

  @override
  void dispose() {
    _disposed = true;
    clear();
    super.dispose();
  }
}

final galleryThumbnailCacheProvider = Provider<GalleryThumbnailCache>((ref) {
  final cache = GalleryThumbnailCache();
  ref.onDispose(cache.clear);
  return cache;
});

final frameImageCacheProvider = Provider<FrameImageCache>((ref) {
  final cache = FrameImageCache();
  ref.onDispose(cache.dispose);
  return cache;
});
