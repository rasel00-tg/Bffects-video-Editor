import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/filmstrip_service.dart';
import '../../../../core/services/thumbnail_cache_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/utils/time_format.dart';
import '../../../editor/application/editor_controller.dart';
import '../../../editor/domain/project_models.dart';

/// Single clip block on the main video track.
///
/// Renders filmstrip frames onto a single [CustomPaint] backed by
/// [FrameImageCache], wrapped in a [RepaintBoundary] so scrolling and playhead
/// movement never cause per-frame widget rebuilds.
class ClipFilmstripTile extends ConsumerWidget {
  const ClipFilmstripTile({
    super.key,
    required this.clip,
    required this.pixelsPerSecond,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  final MediaClip clip;
  final double pixelsPerSecond;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = (clip.duration.inSecondsDouble * pixelsPerSecond).clamp(24.0, 200000.0);
    final frameCache = ref.watch(frameImageCacheProvider);
    final filmstripAsync = ref.watch(
      filmstripProvider(
        FilmstripRequest(
          path: clip.path,
          isStill: clip.isImage,
          sourceDuration: clip.sourceDuration,
        ),
      ),
    );
    final filmstrip = filmstripAsync.value;

    // Persist first extracted frame as the project's cover thumbnail if none exists.
    if (filmstrip != null && filmstrip.frames.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          ref.read(editorControllerProvider.notifier).updateCoverIfMissing(filmstrip.frames.first);
        }
      });
    }

    return RepaintBoundary(
      child: SizedBox(
        width: width,
        height: AppConstants.mainTrackHeight,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                onLongPress: onLongPress,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: CustomPaint(
                    painter: _FilmstripPainter(
                      clip: clip,
                      filmstrip: filmstrip,
                      cache: frameCache,
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: selected ? AppColors.primary : AppColors.divider,
                          width: selected ? 2.2 : 1,
                        ),
                      ),
                      child: _ClipBadges(clip: clip, width: width),
                    ),
                  ),
                ),
              ),
            ),
            if (selected) ...[
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                child: _TrimHandle(
                  clipId: clip.id,
                  isLeft: true,
                  pixelsPerSecond: pixelsPerSecond,
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: _TrimHandle(
                  clipId: clip.id,
                  isLeft: false,
                  pixelsPerSecond: pixelsPerSecond,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ClipBadges extends StatelessWidget {
  const _ClipBadges({required this.clip, required this.width});

  final MediaClip clip;
  final double width;

  @override
  Widget build(BuildContext context) {
    if (width < 46) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _MiniPill(text: TimeFormat.compact(clip.duration)),
            if (clip.speed != 1.0 && width > 82) ...[
              const SizedBox(width: 4),
              _MiniPill(text: '${clip.speed.toStringAsFixed(1)}x', accent: true),
            ],
            if (clip.muted && width > 96) ...[
              const SizedBox(width: 4),
              const _MiniPill(icon: Icons.volume_off_rounded),
            ],
          ],
        ),
      ),
    );
  }
}

class _MiniPill extends StatelessWidget {
  const _MiniPill({this.text, this.icon, this.accent = false});

  final String? text;
  final IconData? icon;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: accent ? AppColors.primary.withValues(alpha: 0.85) : Colors.black54,
        borderRadius: BorderRadius.circular(5),
      ),
      child: icon != null
          ? Icon(icon, size: 11, color: Colors.white)
          : Text(
              text!,
              style: TextStyle(
                color: accent ? Colors.black : Colors.white,
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}

class _TrimHandle extends ConsumerStatefulWidget {
  const _TrimHandle({
    required this.clipId,
    required this.isLeft,
    required this.pixelsPerSecond,
  });

  final String clipId;
  final bool isLeft;
  final double pixelsPerSecond;

  @override
  ConsumerState<_TrimHandle> createState() => _TrimHandleState();
}

class _TrimHandleState extends ConsumerState<_TrimHandle> {
  double _accumulatedPx = 0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) {
        _accumulatedPx = 0;
        Haptics.light();
        ref.read(editorControllerProvider.notifier).beginTrim();
      },
      onHorizontalDragUpdate: (details) {
        _accumulatedPx += details.delta.dx;
        final deltaSec = details.delta.dx / widget.pixelsPerSecond;
        ref.read(editorControllerProvider.notifier).updateTrim(
              clipId: widget.clipId,
              isLeft: widget.isLeft,
              deltaTimeline: secondsToDuration(deltaSec),
            );
        if (_accumulatedPx.abs() >= 18) {
          _accumulatedPx = 0;
          Haptics.selection();
        }
      },
      onHorizontalDragEnd: (_) {
        Haptics.light();
        ref.read(editorControllerProvider.notifier).endTrim();
      },
      onHorizontalDragCancel: () {
        ref.read(editorControllerProvider.notifier).endTrim();
      },
      child: Container(
        width: 18,
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: widget.isLeft
              ? const BorderRadius.horizontal(left: Radius.circular(8))
              : const BorderRadius.horizontal(right: Radius.circular(8)),
        ),
        child: Center(
          child: Container(
            width: 3,
            height: 20,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ),
    );
  }
}

class _FilmstripPainter extends CustomPainter {
  _FilmstripPainter({
    required this.clip,
    required this.filmstrip,
    required this.cache,
  }) : super(repaint: cache);

  final MediaClip clip;
  final Filmstrip? filmstrip;
  final FrameImageCache cache;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = AppColors.clipPlaceholder;
    canvas.drawRect(Offset.zero & size, bg);

    final strip = filmstrip;
    if (strip == null || strip.frames.isEmpty || size.width <= 0 || size.height <= 0) {
      return;
    }

    final tileWidth = size.height * 0.9;
    final count = (size.width / tileWidth).ceil().clamp(1, 2000);
    final imgPaint = Paint()..filterQuality = FilterQuality.low;

    for (var i = 0; i < count; i++) {
      final left = i * tileWidth;
      final right = (left + tileWidth).clamp(0.0, size.width);
      final dst = Rect.fromLTRB(left, 0, right, size.height);
      final frac = ((left + (right - left) * 0.5) / size.width).clamp(0.0, 1.0);
      final offset = Duration(
        microseconds: (clip.duration.inMicroseconds * frac).round(),
      );
      final sourceTime = clip.sourcePositionAt(offset);
      final path = strip.frameAt(sourceTime);
      if (path == null) continue;
      final ui.Image? img = cache.peek(path);
      if (img == null) continue;

      final src = _coverSrcRect(img.width.toDouble(), img.height.toDouble(), dst.size);
      canvas.drawImageRect(img, src, dst, imgPaint);
    }
  }

  Rect _coverSrcRect(double imgW, double imgH, Size dst) {
    final imgAspect = imgW / imgH;
    final dstAspect = dst.width / dst.height;
    if (imgAspect > dstAspect) {
      final cropW = imgH * dstAspect;
      return Rect.fromLTWH((imgW - cropW) / 2, 0, cropW, imgH);
    } else {
      final cropH = imgW / dstAspect;
      return Rect.fromLTWH(0, (imgH - cropH) / 2, imgW, cropH);
    }
  }

  @override
  bool shouldRepaint(_FilmstripPainter old) =>
      old.clip != clip || old.filmstrip != filmstrip || old.cache != cache;
}
