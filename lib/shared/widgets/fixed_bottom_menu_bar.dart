import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/haptics.dart';

enum MainNavTab {
  menu('Menu', Color(0xFF0EA5E9)),
  templates('Templates', Color(0xFFFF5E62)),
  history('History', Color(0xFF10B981)),
  profile('Profile', Color(0xFF7C3AED));

  const MainNavTab(this.label, this.tint);

  final String label;
  final Color tint;
}

/// Fixed, zero-lag bottom navigation bar for the White Light Theme.
///
/// Solid `#FFFFFF` surface with a hairline `#E5E9F0` top border and a subtle
/// top shadow (zero `BackdropFilter` or `saveLayer`). Renders 4 vibrant,
/// multi-layered realistic icons above crisp Bengali labels (`LiAlinurTatsama`).
class FixedBottomMenuBar extends StatelessWidget {
  const FixedBottomMenuBar({
    super.key,
    required this.currentIndex,
    required this.onSelect,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.divider, width: 1)),
          boxShadow: [
            BoxShadow(
              color: Color(0x0D000000),
              blurRadius: 10,
              offset: Offset(0, -2),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
              children: [
                for (var i = 0; i < MainNavTab.values.length; i++)
                  Expanded(
                    child: _NavTabItem(
                      tab: MainNavTab.values[i],
                      active: i == currentIndex,
                      onTap: () {
                        if (i != currentIndex) {
                          Haptics.selection();
                          onSelect(i);
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavTabItem extends StatelessWidget {
  const _NavTabItem({
    required this.tab,
    required this.active,
    required this.onTap,
  });

  final MainNavTab tab;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: 64,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: active ? tab.tint.withValues(alpha: 0.13) : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: AnimatedScale(
                scale: active ? 1.06 : 0.96,
                duration: const Duration(milliseconds: 150),
                curve: Curves.easeOutCubic,
                child: Opacity(
                  opacity: active ? 1.0 : 0.84,
                  child: _RealisticNavIcon(tab: tab),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              tab.label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.15,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RealisticNavIcon extends StatelessWidget {
  const _RealisticNavIcon({required this.tab});

  final MainNavTab tab;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 27,
      child: CustomPaint(
        painter: switch (tab) {
          MainNavTab.menu => const _MenuStudioIconPainter(),
          MainNavTab.templates => const _TemplateClapperIconPainter(),
          MainNavTab.history => const _HistoryClockIconPainter(),
          MainNavTab.profile => const _ProfileBadgeIconPainter(),
        },
        isComplex: true,
        willChange: false,
      ),
    );
  }
}

/// 1. `মেনু` — Vibrant Blue-Cyan realistic studio dashboard / home icon.
class _MenuStudioIconPainter extends CustomPainter {
  const _MenuStudioIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Soft grounded shadow.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.12, h * 0.18, w * 0.76, h * 0.76), Radius.circular(w * 0.24)),
      Paint()..color = const Color(0x220284C7),
    );

    // Rounded glossy Blue-Cyan studio tile.
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.08, h * 0.08, w * 0.84, h * 0.84),
      Radius.circular(w * 0.24),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF38BDF8), Color(0xFF0284C7), Color(0xFF1D4ED8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(body.outerRect),
    );

    // Top specular glass highlight.
    final gloss = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.13, h * 0.11, w * 0.74, h * 0.34),
      Radius.circular(w * 0.18),
    );
    canvas.drawRRect(
      gloss,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0x66FFFFFF), Color(0x00FFFFFF)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(gloss.outerRect),
    );

    // Crisp 4-tile studio dashboard blocks inside.
    final tileWhite = Paint()..color = const Color(0xFFFFFFFF);
    final tileCyan = Paint()..color = const Color(0xFFBAE6FD);
    final r = Radius.circular(w * 0.07);
    final s = w * 0.24;

    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.23, h * 0.23, s, s), r), tileWhite);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.53, h * 0.23, s, s), r), tileCyan);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.23, h * 0.53, s, s), r), tileCyan);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.53, h * 0.53, s, s), r), tileWhite);
  }

  @override
  bool shouldRepaint(_MenuStudioIconPainter oldDelegate) => false;
}

/// 2. `টেমপ্লেট` — Vibrant Coral-Orange & Magenta realistic film-clapper reel icon.
class _TemplateClapperIconPainter extends CustomPainter {
  const _TemplateClapperIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Grounded soft shadow.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.12, h * 0.28, w * 0.78, h * 0.66), Radius.circular(w * 0.18)),
      Paint()..color = const Color(0x26E11D48),
    );

    // Main film slate body (Coral-Orange to Magenta).
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.08, h * 0.30, w * 0.84, h * 0.62),
      Radius.circular(w * 0.18),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFF9A44), Color(0xFFFF4E6A), Color(0xFFD92672)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(body.outerRect),
    );

    // Slightly tilted top clapper hinge bar.
    canvas.save();
    canvas.translate(w * 0.10, h * 0.24);
    canvas.rotate(-0.14);
    final bar = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, -h * 0.11, w * 0.80, h * 0.20),
      Radius.circular(w * 0.08),
    );
    canvas.drawRRect(
      bar,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFFB347), Color(0xFFFF5E62)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ).createShader(bar.outerRect),
    );
    // Crisp white diagonal clapper stripes.
    final stripePaint = Paint()..color = const Color(0xE6FFFFFF);
    for (final x in [w * 0.14, w * 0.38, w * 0.60]) {
      final p = Path()
        ..moveTo(x, -h * 0.11)
        ..lineTo(x + w * 0.11, -h * 0.11)
        ..lineTo(x + w * 0.05, h * 0.09)
        ..lineTo(x - w * 0.06, h * 0.09)
        ..close();
      canvas.drawPath(p, stripePaint);
    }
    canvas.restore();

    // Gloss highlight on slate body.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.14, h * 0.34, w * 0.72, h * 0.18),
        Radius.circular(w * 0.10),
      ),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0x44FFFFFF), Color(0x00FFFFFF)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(0, h * 0.34, w, h * 0.18)),
    );

    // Crisp white play triangle emblem in center.
    final play = Path()
      ..moveTo(w * 0.42, h * 0.48)
      ..lineTo(w * 0.65, h * 0.61)
      ..lineTo(w * 0.42, h * 0.74)
      ..close();
    canvas.drawPath(play, Paint()..color = const Color(0xFFFFFFFF));
  }

  @override
  bool shouldRepaint(_TemplateClapperIconPainter oldDelegate) => false;
}

/// 3. `হিস্ট্রি` — Vibrant Emerald-Teal realistic clock / video timeline history icon.
class _HistoryClockIconPainter extends CustomPainter {
  const _HistoryClockIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = Offset(w * 0.50, h * 0.52);
    final r = w * 0.42;

    // Grounded soft emerald shadow.
    canvas.drawCircle(
      Offset(c.dx, c.dy + h * 0.07),
      r * 0.94,
      Paint()..color = const Color(0x26059669),
    );

    // Vibrant Emerald-Teal outer dial.
    final dialRect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF34D399), Color(0xFF10B981), Color(0xFF0D9488)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(dialRect),
    );

    // Soft glass highlight arc on upper half.
    canvas.drawCircle(
      Offset(c.dx, c.dy - r * 0.18),
      r * 0.72,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0x55FFFFFF), Color(0x00FFFFFF)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(dialRect),
    );

    // Subtle inner clock track ring.
    canvas.drawCircle(
      c,
      r * 0.72,
      Paint()
        ..color = const Color(0x33FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Rewind arrow accent at top-left rim.
    final arcPaint = Paint()
      ..color = const Color(0xFFE6FFFA)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r * 0.72),
      -math.pi * 0.85,
      math.pi * 0.55,
      false,
      arcPaint,
    );

    // Crisp white clock hands.
    final handPaint = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(c, Offset(c.dx, c.dy - r * 0.46), handPaint);
    canvas.drawLine(c, Offset(c.dx + r * 0.38, c.dy + r * 0.16), handPaint);

    // Center amber-white pin dot.
    canvas.drawCircle(c, 2.0, Paint()..color = const Color(0xFFFEF08A));
  }

  @override
  bool shouldRepaint(_HistoryClockIconPainter oldDelegate) => false;
}

/// 4. `প্রোফাইল` — Vibrant Royal Violet & Amber-Gold realistic user profile badge icon.
class _ProfileBadgeIconPainter extends CustomPainter {
  const _ProfileBadgeIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = Offset(w * 0.50, h * 0.51);
    final r = w * 0.42;

    // Grounded violet shadow.
    canvas.drawCircle(
      Offset(c.dx, c.dy + h * 0.07),
      r * 0.94,
      Paint()..color = const Color(0x286D28D9),
    );

    // Outer Amber-Gold rim ring.
    final outerRect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFDE047), Color(0xFFF59E0B), Color(0xFFD97706)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(outerRect),
    );

    // Inner Royal Violet medallion.
    final innerR = r * 0.85;
    final innerRect = Rect.fromCircle(center: c, radius: innerR);
    canvas.drawCircle(
      c,
      innerR,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFA78BFA), Color(0xFF7C3AED), Color(0xFF5B21B6)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(innerRect),
    );

    // Top gloss highlight.
    canvas.drawCircle(
      Offset(c.dx, c.dy - innerR * 0.24),
      innerR * 0.64,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0x4DFFFFFF), Color(0x00FFFFFF)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(innerRect),
    );

    // Sculpted white-gold user head & shoulders.
    final bustPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFFFFFFF), Color(0xFFFEF3C7)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(innerRect);

    canvas.drawCircle(Offset(c.dx, c.dy - innerR * 0.24), innerR * 0.28, bustPaint);

    final shoulders = Path()
      ..moveTo(c.dx - innerR * 0.54, c.dy + innerR * 0.58)
      ..cubicTo(
        c.dx - innerR * 0.48,
        c.dy + innerR * 0.14,
        c.dx + innerR * 0.48,
        c.dy + innerR * 0.14,
        c.dx + innerR * 0.54,
        c.dy + innerR * 0.58,
      )
      ..close();
    canvas.save();
    canvas.clipPath(Path()..addOval(innerRect));
    canvas.drawPath(shoulders, bustPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ProfileBadgeIconPainter oldDelegate) => false;
}
