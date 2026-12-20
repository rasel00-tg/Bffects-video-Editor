import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_manager/photo_manager.dart';

import '../../../core/services/thumbnail_cache_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/utils/time_format.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/widgets/studio_icon.dart';
import '../../../shared/widgets/studio_sheet.dart';
import '../../editor/domain/project_models.dart';
import '../application/media_picker_controller.dart';

/// Full-screen gallery picker. Pops with the imported `List<MediaClip>`
/// (or `null` if the user backs out).
class MediaPickerScreen extends ConsumerStatefulWidget {
  const MediaPickerScreen({super.key, this.initialTab = MediaPickerTab.all});

  final MediaPickerTab initialTab;

  static Future<List<MediaClip>?> open(
    BuildContext context, {
    MediaPickerTab initialTab = MediaPickerTab.all,
  }) {
    return Navigator.of(context).push<List<MediaClip>>(
      MaterialPageRoute(builder: (_) => MediaPickerScreen(initialTab: initialTab)),
    );
  }

  @override
  ConsumerState<MediaPickerScreen> createState() => _MediaPickerScreenState();
}

class _MediaPickerScreenState extends ConsumerState<MediaPickerScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: MediaPickerTab.values.length,
    vsync: this,
    initialIndex: widget.initialTab.index,
  );
  PermissionState? _permission;
  final ValueNotifier<String?> _importProgress = ValueNotifier(null);

  @override
  void initState() {
    super.initState();
    _requestPermission();
  }

  Future<void> _requestPermission() async {
    final state = await PhotoManager.requestPermissionExtend();
    if (mounted) setState(() => _permission = state);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _importProgress.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final selected = ref.read(pickerSelectionProvider);
    if (selected.isEmpty || _importProgress.value != null) return;
    Haptics.light();
    _importProgress.value = 'Preparing…';
    final clips = await ref.read(mediaImportServiceProvider).import(
      selected,
      onProgress: (d, t) => _importProgress.value = 'Preparing $d / $t',
    );
    if (!mounted) return;
    _importProgress.value = null;
    if (clips.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selected media could not be opened.')),
      );
      return;
    }
    Navigator.of(context).pop(clips);
  }

  @override
  Widget build(BuildContext context) {
    final permission = _permission;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Select media'),
        bottom: permission?.hasAccess == true
            ? TabBar(
                controller: _tabs,
                tabs: [for (final t in MediaPickerTab.values) Tab(text: t.label)],
              )
            : null,
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: switch (permission) {
              null => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
              final p when p.hasAccess => TabBarView(
                  controller: _tabs,
                  children: [for (final t in MediaPickerTab.values) _AssetGrid(tab: t)],
                ),
              _ => Center(
                  child: EmptyState(
                    icon: const StudioIcon(AppIcons.photos, size: 64),
                    title: 'Allow access to your gallery',
                    message: 'Bffects needs permission to show your videos and photos so you '
                        'can add them to your project.',
                    action: AccentButton(
                      label: 'Open Settings',
                      icon: Icons.settings_rounded,
                      onPressed: () async {
                        await PhotoManager.openSetting();
                        _requestPermission();
                      },
                    ),
                  ),
                ),
            },
          ),
          Positioned(
            right: 16,
            bottom: 0,
            child: SafeArea(child: _AddButtonSlot(onConfirm: _confirm)),
          ),
          ValueListenableBuilder<String?>(
            valueListenable: _importProgress,
            builder: (context, label, _) {
              if (label == null) return const SizedBox.shrink();
              return Positioned.fill(
                child: ColoredBox(
                  color: Colors.black54,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: 14),
                          Text(label, style: Theme.of(context).textTheme.titleSmall),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Isolated so selection changes rebuild only the button.
class _AddButtonSlot extends ConsumerWidget {
  const _AddButtonSlot({required this.onConfirm});

  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(pickerSelectionProvider.select((s) => s.length));
    return AnimatedSlide(
      offset: count > 0 ? Offset.zero : const Offset(0, 2),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: AccentButton(
          label: 'Add ($count)',
          icon: Icons.check_rounded,
          onPressed: count > 0 ? onConfirm : null,
        ),
      ),
    );
  }
}

class _AssetGrid extends StatefulWidget {
  const _AssetGrid({required this.tab});

  final MediaPickerTab tab;

  @override
  State<_AssetGrid> createState() => _AssetGridState();
}

class _AssetGridState extends State<_AssetGrid> with AutomaticKeepAliveClientMixin {
  late final AssetPager _pager = AssetPager(widget.tab);
  bool _ready = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _pager.init().then((_) {
      if (mounted) setState(() => _ready = true);
    });
  }

  void _maybeLoadMore(int index) {
    if (index < _pager.assets.length - 40 || !_pager.hasMore) return;
    _pager.loadMore().then((added) {
      if (added && mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (!_ready) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    if (_pager.assets.isEmpty) {
      return Center(
        child: EmptyState(
          icon: StudioIcon(
            widget.tab == MediaPickerTab.photos ? AppIcons.photos : AppIcons.videos,
            size: 60,
          ),
          title: 'Nothing here yet',
          message: widget.tab == MediaPickerTab.photos
              ? 'Photos on your device will appear here.'
              : widget.tab == MediaPickerTab.videos
                  ? 'Videos on your device will appear here.'
                  : 'Videos and photos on your device will appear here.',
        ),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(2, 2, 2, 96),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 2,
        crossAxisSpacing: 2,
      ),
      itemCount: _pager.assets.length,
      itemBuilder: (context, index) {
        _maybeLoadMore(index);
        final asset = _pager.assets[index];
        return _AssetCell(key: ValueKey(asset.id), asset: asset);
      },
    );
  }
}

class _AssetCell extends ConsumerWidget {
  const _AssetCell({super.key, required this.asset});

  final AssetEntity asset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final number = ref.watch(selectionIndexProvider(asset.id));
    final selected = number > 0;
    return RepaintBoundary(
      child: GestureDetector(
        onTap: () {
          Haptics.selection();
          ref.read(pickerSelectionProvider.notifier).toggle(asset);
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            _AssetThumb(asset: asset),
            if (selected) const ColoredBox(color: Color(0x5500D4FF)),
            if (asset.type == AssetType.video)
              Positioned(
                right: 5,
                bottom: 4,
                child: Text(
                  TimeFormat.clock(asset.videoDuration),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    shadows: [Shadow(color: Colors.black87, blurRadius: 4)],
                  ),
                ),
              ),
            Positioned(
              right: 5,
              top: 5,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? AppColors.primary : Colors.black26,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: selected
                    ? Text(
                        '$number',
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      )
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lazy thumbnail: served synchronously from the LRU cache when warm,
/// otherwise fetched once and faded in.
class _AssetThumb extends ConsumerStatefulWidget {
  const _AssetThumb({required this.asset});

  final AssetEntity asset;

  @override
  ConsumerState<_AssetThumb> createState() => _AssetThumbState();
}

class _AssetThumbState extends ConsumerState<_AssetThumb> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    final cache = ref.read(galleryThumbnailCacheProvider);
    _bytes = cache.peek(widget.asset.id);
    if (_bytes == null) {
      cache.load(widget.asset).then((b) {
        if (mounted && b != null) setState(() => _bytes = b);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    if (bytes == null) return const ColoredBox(color: AppColors.surface);
    return Image.memory(
      bytes,
      fit: BoxFit.cover,
      cacheWidth: 240,
      gaplessPlayback: true,
      filterQuality: FilterQuality.low,
    );
  }
}
