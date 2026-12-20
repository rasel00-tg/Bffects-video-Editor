import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Zero-lag, GPU-friendly animated white background:
/// 1. Static `#FFFFFF` canvas + radial-faded square grid (`#D8DCE3`) painted
///    in a single GPU pass with a cached `Path` and radial `Shader` (ZERO
///    `saveLayer`, ZERO per-frame repaints).
/// 2. Two floating white paper-cutout corner shapes each rasterized ONCE inside
///    their own `RepaintBoundary` using lightweight multi-step soft shadow
///    layers (ZERO runtime `MaskFilter.blur` or `BackdropFilter`).
/// 3. Animated purely via hardware-accelerated `Transform` matrices (`AnimatedBuilder`
///    with static `child`), and automatically paused when `disableAnimations` is
///    enabled or when the app is backgrounded.
class AnimatedWhiteBackground extends StatefulWidget {
  const AnimatedWhiteBackground({super.key});

  @override
  State<AnimatedWhiteBackground> createState() => _AnimatedWhiteBackgroundState();
}

class _AnimatedWhiteBackgroundState extends State<AnimatedWhiteBackground>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 5200),
  );

  bool _appResumed = true;
  bool _disableAnimations = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _syncAnimationState();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    _syncAnimationState();
  }

  void _syncAnimationState() {
    final shouldRun = _appResumed && !_disableAnimations;
    if (shouldRun && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!shouldRun && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFFFFFFFF),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          final shapeScale =
              (math.min(size.width, size.height) * 0.56).clamp(180.0, 320.0);
          final boxExtent = shapeScale * 1.9;

          // Static rasterized corner texture — painted once and reused every frame.
          final staticCutout = RepaintBoundary(
            child: SizedBox.square(
              dimension: boxExtent,
              child: CustomPaint(
                painter: _StaticPaperCutoutPainter(scale: shapeScale),
                isComplex: true,
                willChange: false,
              ),
            ),
          );

          return Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.hardEdge,
            children: [
              // 1. Static white + radial-faded grid (never repaints on ticks).
              const RepaintBoundary(
                child: CustomPaint(
                  painter: _StaticFadedGridPainter(),
                  isComplex: true,
                  willChange: false,
                  child: SizedBox.expand(),
                ),
              ),
              // 2. Top-left corner paper cutout animated purely via GPU matrix.
              Positioned(
                left: size.width * 0.04 - boxExtent / 2,
                top: size.height * 0.03 - boxExtent / 2,
                child: AnimatedBuilder(
                  animation: _controller,
                  child: staticCutout,
                  builder: (_, child) {
                    final phase = _controller.value * 2 * math.pi;
                    final sinA = math.sin(phase);
                    final cosA = math.cos(phase);
                    return Transform.translate(
                      offset: Offset(cosA * 5.0, sinA * 6.0),
                      child: Transform.rotate(
                        angle: -0.35 + sinA * 0.085,
                        child: child,
                      ),
                    );
                  },
                ),
              ),
              // 3. Bottom-right corner paper cutout animated purely via GPU matrix.
              Positioned(
                left: size.width * 0.96 - boxExtent / 2,
                top: size.height * 0.97 - boxExtent / 2,
                child: AnimatedBuilder(
                  animation: _controller,
                  child: staticCutout,
                  builder: (_, child) {
                    final phase = _controller.value * 2 * math.pi;
                    final sinA = math.sin(phase);
                    final cosA = math.cos(phase);
                    return Transform.translate(
                      offset: Offset(-cosA * 5.0, -sinA * 6.0),
                      child: Transform.rotate(
                        angle: math.pi - 0.35 - sinA * 0.085,
                        child: child,
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Static centered square grid painted in a single pass using a cached [Path]
/// and radial alpha [Shader] directly on the stroke [Paint] (zero `saveLayer`).
class _StaticFadedGridPainter extends CustomPainter {
  const _StaticFadedGridPainter();

  static const double _cellSize = 44.0;

  static Size? _cachedSize;
  static Path? _cachedPath;
  static Paint? _cachedPaint;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    if (_cachedSize != size || _cachedPath == null || _cachedPaint == null) {
      _cachedSize = size;
      final cx = size.width * 0.5;
      final cy = size.height * 0.5;

      final path = Path();
      final startX = cx - ((cx / _cellSize).ceil() * _cellSize);
      for (double x = startX; x <= size.width; x += _cellSize) {
        path
          ..moveTo(x, 0)
          ..lineTo(x, size.height);
      }
      final startY = cy - ((cy / _cellSize).ceil() * _cellSize);
      for (double y = startY; y <= size.height; y += _cellSize) {
        path
          ..moveTo(0, y)
          ..lineTo(size.width, y);
      }
      _cachedPath = path;

      final radius = math.min(size.width, size.height) * 0.62;
      _cachedPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..shader = ui.Gradient.radial(
          Offset(cx, cy),
          radius,
          const [
            Color(0xB8D8DCE3),
            Color(0x94D8DCE3),
            Color(0x00D8DCE3),
          ],
          const [0.0, 0.52, 1.0],
        );
    }

    canvas.drawPath(_cachedPath!, _cachedPaint!);
  }

  @override
  bool shouldRepaint(_StaticFadedGridPainter oldDelegate) => false;
}

/// Static paper-cutout double-lobe silhouette with zero runtime Gaussian blur.
/// Soft ambient depth is created by 4 stepped, low-opacity vector layers and
/// cached once into its enclosing `RepaintBoundary`.
class _StaticPaperCutoutPainter extends CustomPainter {
  const _StaticPaperCutoutPainter({required this.scale});

  final double scale;

  static const _shadowSteps = <(double dy, double scaleBoost, int alpha)>[
    (16.0, 1.07, 0x05),
    (12.0, 1.045, 0x07),
    (8.0, 1.025, 0x09),
    (4.0, 1.01, 0x0B),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final basePath = _buildDoubleLobePath(scale);

    canvas.save();
    canvas.translate(center.dx, center.dy);

    // Multi-step ultra-lightweight soft shadow (no MaskFilter.blur).
    final shadowPaint = Paint()..style = PaintingStyle.fill;
    for (final (dy, boost, alpha) in _shadowSteps) {
      shadowPaint.color = Color.fromARGB(alpha, 0, 0, 0);
      canvas.save();
      canvas.translate(0, dy);
      canvas.scale(boost);
      canvas.drawPath(basePath, shadowPaint);
      canvas.restore();
    }

    // Crisp pure-white layered paper surface.
    canvas.drawPath(
      basePath,
      Paint()
        ..color = const Color(0xFFFFFFFF)
        ..style = PaintingStyle.fill,
    );

    canvas.restore();
  }

  Path _buildDoubleLobePath(double s) {
    final p = Path();
    p.moveTo(0, s * 0.62);
    p.cubicTo(
      s * 0.68,
      s * 0.36,
      s * 0.84,
      -s * 0.24,
      s * 0.42,
      -s * 0.52,
    );
    p.cubicTo(
      s * 0.16,
      -s * 0.68,
      s * 0.04,
      -s * 0.44,
      0,
      -s * 0.32,
    );
    p.cubicTo(
      -s * 0.04,
      -s * 0.44,
      -s * 0.16,
      -s * 0.68,
      -s * 0.42,
      -s * 0.52,
    );
    p.cubicTo(
      -s * 0.84,
      -s * 0.24,
      -s * 0.68,
      s * 0.36,
      0,
      s * 0.62,
    );
    p.close();
    return p;
  }

  @override
  bool shouldRepaint(_StaticPaperCutoutPainter oldDelegate) =>
      oldDelegate.scale != scale;
}
