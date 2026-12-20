import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/time_format.dart';

/// Dynamic time ruler painted on a single canvas pass. Adapts major/minor tick
/// intervals to [pixelsPerSecond] so labels never collide at any zoom level.
class TimeRuler extends StatelessWidget {
  const TimeRuler({
    super.key,
    required this.totalDuration,
    required this.pixelsPerSecond,
    required this.leadPadding,
    required this.fps,
  });

  final Duration totalDuration;
  final double pixelsPerSecond;
  final double leadPadding;
  final int fps;

  @override
  Widget build(BuildContext context) {
    final contentWidth =
        (totalDuration.inSecondsDouble * pixelsPerSecond).clamp(0.0, 200000.0);
    return RepaintBoundary(
      child: SizedBox(
        width: contentWidth + leadPadding * 2,
        height: 24,
        child: CustomPaint(
          painter: _TimeRulerPainter(
            totalSeconds: totalDuration.inSecondsDouble,
            pixelsPerSecond: pixelsPerSecond,
            leadPadding: leadPadding,
            fps: fps,
          ),
        ),
      ),
    );
  }
}

class _TimeRulerPainter extends CustomPainter {
  _TimeRulerPainter({
    required this.totalSeconds,
    required this.pixelsPerSecond,
    required this.leadPadding,
    required this.fps,
  });

  final double totalSeconds;
  final double pixelsPerSecond;
  final double leadPadding;
  final int fps;

  static const _intervals = <double>[
    0.1,
    0.2,
    0.5,
    1,
    2,
    5,
    10,
    15,
    30,
    60,
    120,
    300,
  ];

  double _pickMajorInterval() {
    for (final s in _intervals) {
      if (s * pixelsPerSecond >= 68) return s;
    }
    return 600;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final major = _pickMajorInterval();
    final minor = major / 5;
    final showFrames = major < 1.0;

    final majorPaint = Paint()
      ..color = AppColors.textMuted
      ..strokeWidth = 1;
    final minorPaint = Paint()
      ..color = AppColors.divider
      ..strokeWidth = 1;

    final maxSec = (totalSeconds + major).clamp(major * 2, 36000.0);
    final stepCount = (maxSec / minor).ceil();

    final textPainter = TextPainter(
      textDirection: TextDirection.ltr,
    );

    for (var i = 0; i <= stepCount; i++) {
      final sec = i * minor;
      final x = leadPadding + sec * pixelsPerSecond;
      if (x > size.width) break;

      final isMajor = i % 5 == 0;
      if (isMajor) {
        canvas.drawLine(Offset(x, size.height - 9), Offset(x, size.height), majorPaint);
        final label = TimeFormat.ruler(
          secondsToDuration(sec),
          showFrames: showFrames,
          fps: fps,
        );
        textPainter.text = TextSpan(
          text: label,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 10,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        );
        textPainter.layout();
        textPainter.paint(canvas, Offset(x - textPainter.width / 2, 1));
      } else {
        canvas.drawLine(Offset(x, size.height - 4), Offset(x, size.height), minorPaint);
      }
    }
  }

  @override
  bool shouldRepaint(_TimeRulerPainter old) =>
      old.totalSeconds != totalSeconds ||
      old.pixelsPerSecond != pixelsPerSecond ||
      old.leadPadding != leadPadding ||
      old.fps != fps;
}
