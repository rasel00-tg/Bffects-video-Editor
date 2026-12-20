import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/media_probe_service.dart';
import '../../../core/utils/id_generator.dart';
import '../../editor/domain/project_models.dart';

enum MediaPickerTab {
  all('All', RequestType.common),
  videos('Videos', RequestType.video),
  photos('Photos', RequestType.image);

  const MediaPickerTab(this.label, this.requestType);

  final String label;
  final RequestType requestType;
}

/// Ordered multi-selection shared across tabs. Cells watch their own index via
/// `select`, so toggling one item rebuilds only the affected cells.
class PickerSelection extends Notifier<List<AssetEntity>> {
  @override
  List<AssetEntity> build() => const [];

  void toggle(AssetEntity asset) {
    final i = state.indexWhere((a) => a.id == asset.id);
    if (i >= 0) {
      state = [...state]..removeAt(i);
    } else {
      state = [...state, asset];
    }
  }

  void clear() => state = const [];
}

final pickerSelectionProvider =
    NotifierProvider.autoDispose<PickerSelection, List<AssetEntity>>(PickerSelection.new);

/// 1-based selection number for [assetId], or 0 when not selected.
final selectionIndexProvider = Provider.autoDispose.family<int, String>((ref, assetId) {
  return ref.watch(
    pickerSelectionProvider.select((list) => list.indexWhere((a) => a.id == assetId) + 1),
  );
});

/// Paged loader for one gallery tab. Pages are fetched on demand as the grid
/// approaches the end of loaded content.
class AssetPager {
  AssetPager(this.tab);

  static const int pageSize = 120;

  final MediaPickerTab tab;
  final List<AssetEntity> assets = [];
  AssetPathEntity? _path;
  int _total = 0;
  int _page = 0;
  bool _loading = false;
  bool initialised = false;

  int get total => _total;
  bool get hasMore => assets.length < _total;

  Future<void> init() async {
    final paths = await PhotoManager.getAssetPathList(
      onlyAll: true,
      type: tab.requestType,
      filterOption: FilterOptionGroup(
        orders: [const OrderOption(type: OrderOptionType.createDate, asc: false)],
      ),
    );
    _path = paths.isEmpty ? null : paths.first;
    _total = await _path?.assetCountAsync ?? 0;
    initialised = true;
    await loadMore();
  }

  /// Returns `true` if new items were appended.
  Future<bool> loadMore() async {
    final path = _path;
    if (path == null || _loading || !hasMore && _page > 0) return false;
    _loading = true;
    try {
      final next = await path.getAssetListPaged(page: _page, size: pageSize);
      _page++;
      assets.addAll(next);
      return next.isNotEmpty;
    } finally {
      _loading = false;
    }
  }
}

/// Converts selected gallery assets into timeline clips: resolves local file
/// paths and probes precise duration + audio presence (native threads).
class MediaImportService {
  MediaImportService(this._probe);

  final MediaProbeService _probe;

  Future<List<MediaClip>> import(
    List<AssetEntity> assets, {
    void Function(int done, int total)? onProgress,
  }) async {
    final out = <MediaClip>[];
    var done = 0;
    for (final asset in assets) {
      final clip = await _toClip(asset);
      if (clip != null) out.add(clip);
      done++;
      onProgress?.call(done, assets.length);
    }
    return out;
  }

  Future<MediaClip?> _toClip(AssetEntity asset) async {
    final file = await asset.file;
    if (file == null) return null;
    final w = asset.orientatedWidth;
    final h = asset.orientatedHeight;
    if (asset.type == AssetType.video) {
      final facts = await _probe.probe(file.path);
      final duration = facts.duration ?? asset.videoDuration;
      if (duration <= AppConstants.minClipDuration) return null;
      return MediaClip(
        id: IdGenerator.next(),
        type: ClipType.video,
        path: file.path,
        assetId: asset.id,
        sourceDuration: duration,
        inPoint: Duration.zero,
        outPoint: duration,
        width: w,
        height: h,
        hasAudio: facts.hasAudio,
      );
    }
    if (asset.type == AssetType.image) {
      return MediaClip(
        id: IdGenerator.next(),
        type: ClipType.image,
        path: file.path,
        assetId: asset.id,
        sourceDuration: AppConstants.maxImageDuration,
        inPoint: Duration.zero,
        outPoint: AppConstants.defaultImageDuration,
        width: w,
        height: h,
        hasAudio: false,
      );
    }
    return null;
  }

  /// Re-resolves a clip's file path if the OS relocated the cached copy
  /// (common on iOS between launches).
  static Future<MediaClip> relink(MediaClip clip) async {
    final id = clip.assetId;
    if (id == null) return clip;
    final asset = await AssetEntity.fromId(id);
    final file = await asset?.file;
    if (file == null) return clip;
    return file.path == clip.path ? clip : clip.copyWith(path: file.path);
  }
}

final mediaImportServiceProvider =
    Provider<MediaImportService>((ref) => MediaImportService(ref.watch(mediaProbeServiceProvider)));
