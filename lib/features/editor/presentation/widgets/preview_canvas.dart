import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/utils/time_format.dart';
import '../../../../shared/widgets/buttons.dart';
import '../../application/editor_controller.dart';
import '../../application/playback_engine.dart';
import '../../domain/project_models.dart';

/// Isolated hardware-accelerated video/image preview + transport controls bar.
class PreviewCanvas extends ConsumerWidget {
  const PreviewCanvas({
    super.key,
    required this.frameListenable,
    required this.onTogglePlay,
  });

  final ValueListenable<PreviewFrame> frameListenable;
  final VoidCallback onTogglePlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ratio = ref.watch(editorControllerProvider.select((s) => s.project.aspectRatio));
    final bg = ref.watch(editorControllerProvider.select((s) => s.project.background));

    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Center(
              child: RepaintBoundary(
                child: AspectRatio(
                  aspectRatio: ratio.value,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: ValueListenableBuilder<PreviewFrame>(
                      valueListenable: frameListenable,
                      builder: (context, frame, _) => _CanvasViewport(
                        frame: frame,
                        background: bg,
                        onTap: onTogglePlay,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        _TransportBar(onTogglePlay: onTogglePlay),
      ],
    );
  }
}

class _CanvasViewport extends StatelessWidget {
  const _CanvasViewport({
    required this.frame,
    required this.background,
    required this.onTap,
  });

  final PreviewFrame frame;
  final CanvasBackground background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final clip = frame.clip;
    if (clip == null) {
      return const ColoredBox(
        color: AppColors.surface,
        child: Center(
          child: Text(
            'Add media to preview',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13),
          ),
        ),
      );
    }

    final media = _buildMedia(clip, frame.controller, frame.isReady);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (background.type == CanvasBackgroundType.blur)
            _BlurredBackdrop(clip: clip, controller: frame.controller, isReady: frame.isReady)
          else
            ColoredBox(color: Color(background.color)),
          Center(child: media),
        ],
      ),
    );
  }

  Widget _buildMedia(MediaClip clip, VideoPlayerController? ctrl, bool isReady) {
    if (clip.isImage) {
      return Image.file(
        File(clip.path),
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const Icon(Icons.broken_image_rounded, color: AppColors.textMuted),
      );
    }
    if (ctrl == null || !isReady || !ctrl.value.isInitialized) {
      return const SizedBox.square(
        dimension: 24,
        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
      );
    }
    return AspectRatio(
      aspectRatio: ctrl.value.aspectRatio > 0 ? ctrl.value.aspectRatio : 16 / 9,
      child: VideoPlayer(ctrl),
    );
  }
}

class _BlurredBackdrop extends StatelessWidget {
  const _BlurredBackdrop({
    required this.clip,
    required this.controller,
    required this.isReady,
  });

  final MediaClip clip;
  final VideoPlayerController? controller;
  final bool isReady;

  @override
  Widget build(BuildContext context) {
    Widget bg;
    if (clip.isImage) {
      bg = Image.file(File(clip.path), fit: BoxFit.cover, gaplessPlayback: true);
    } else if (controller != null && isReady && controller!.value.isInitialized) {
      bg = FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: controller!.value.size.width > 0 ? controller!.value.size.width : 16,
          height: controller!.value.size.height > 0 ? controller!.value.size.height : 9,
          child: VideoPlayer(controller!),
        ),
      );
    } else {
      return const ColoredBox(color: Colors.black);
    }

    return ImageFiltered(
      imageFilter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20, tileMode: TileMode.clamp),
      child: ColorFiltered(
        colorFilter: const ColorFilter.mode(Color(0x55000000), BlendMode.darken),
        child: bg,
      ),
    );
  }
}

class _TransportBar extends ConsumerWidget {
  const _TransportBar({required this.onTogglePlay});

  final VoidCallback onTogglePlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(editorControllerProvider.notifier);
    final total = ref.watch(editorControllerProvider.select((s) => s.project.duration));
    final canUndo = ref.watch(editorControllerProvider.select((s) => s.canUndo));
    final canRedo = ref.watch(editorControllerProvider.select((s) => s.canRedo));

    return SizedBox(
      height: 44,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            // Live timecode updates independently via ValueListenableBuilder.
            Expanded(
              child: ValueListenableBuilder<Duration>(
                valueListenable: ctrl.playhead,
                builder: (context, pos, _) {
                  return Text(
                    '${TimeFormat.clock(pos)} / ${TimeFormat.clock(total)}',
                    style: AppTypography.timecode,
                  );
                },
              ),
            ),
            ValueListenableBuilder<bool>(
              valueListenable: ctrl.isPlaying,
              builder: (context, playing, _) {
                return Pressable(
                  onTap: () {
                    Haptics.selection();
                    onTogglePlay();
                  },
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: AppColors.control,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      color: AppColors.textPrimary,
                      size: 22,
                    ),
                  ),
                );
              },
            ),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.undo_rounded,
                      size: 20,
                      color: canUndo ? AppColors.textPrimary : AppColors.textMuted,
                    ),
                    tooltip: 'Undo',
                    onPressed: canUndo
                        ? () {
                            Haptics.selection();
                            ctrl.undo();
                          }
                        : null,
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.redo_rounded,
                      size: 20,
                      color: canRedo ? AppColors.textPrimary : AppColors.textMuted,
                    ),
                    tooltip: 'Redo',
                    onPressed: canRedo
                        ? () {
                            Haptics.selection();
                            ctrl.redo();
                          }
                        : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
