import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../shared/widgets/buttons.dart';
import '../auth_controller.dart';

/// Opens a spacious, centered large Sign-In modal dialog in the middle of the
/// screen with a fast `180ms` fade + scale animation (zero `BackdropFilter`).
Future<void> showSignInDialog(BuildContext context) {
  Haptics.selection();
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Sign in',
    barrierColor: Colors.black.withValues(alpha: 0.45),
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (dialogContext, _, _) => const _SignInModalCard(),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _SignInModalCard extends ConsumerStatefulWidget {
  const _SignInModalCard();

  @override
  ConsumerState<_SignInModalCard> createState() => _SignInModalCardState();
}

class _SignInModalCardState extends ConsumerState<_SignInModalCard> {
  AuthProviderType? _busyProvider;
  String? _notice;

  Future<void> _handleProvider(AuthProviderType provider) async {
    if (_busyProvider != null) return;
    Haptics.selection();
    setState(() {
      _busyProvider = provider;
      _notice = null;
    });

    final ctrl = ref.read(authControllerProvider.notifier);
    final result = switch (provider) {
      AuthProviderType.google => await ctrl.signInWithGoogle(),
      AuthProviderType.tiktok => await ctrl.signInWithTikTok(),
      AuthProviderType.facebook => await ctrl.signInWithFacebook(),
    };

    if (!mounted) return;
    if (result.success) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _busyProvider = null;
      _notice = result.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;

    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: RepaintBoundary(
              child: Material(
                color: Colors.transparent,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.divider),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x24000000),
                        blurRadius: 28,
                        offset: Offset(0, 12),
                      ),
                    ],
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 16, 22, 26),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Top-right close button.
                        Align(
                          alignment: Alignment.centerRight,
                          child: Pressable(
                            onTap: () => Navigator.of(context).pop(),
                            child: Container(
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                color: AppColors.control,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                        // Centered app logo badge.
                        Center(
                          child: Container(
                            width: 64,
                            height: 64,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.divider, width: 1.2),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x10000000),
                                  blurRadius: 12,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ClipOval(
                              child: Center(
                                child: Image.asset(
                                  'assets/icons/applogo.png',
                                  width: 56,
                                  height: 56,
                                  alignment: Alignment.center,
                                  fit: BoxFit.contain,
                                  cacheWidth: 192,
                                  cacheHeight: 192,
                                  gaplessPlayback: true,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Welcome to Bffects',
                          style: t.headlineSmall?.copyWith(
                            fontSize: 21,
                            color: AppColors.textPrimary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Connect your account to sync preferences',
                          style: t.bodyMedium?.copyWith(color: AppColors.textSecondary),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 24),
                        _OAuthProviderButton(
                          label: 'Continue with Google',
                          logo: const _GoogleBrandLogo(),
                          busy: _busyProvider == AuthProviderType.google,
                          onTap: () => _handleProvider(AuthProviderType.google),
                        ),
                        const SizedBox(height: 12),
                        _OAuthProviderButton(
                          label: 'Continue with TikTok',
                          logo: const _TikTokBrandLogo(),
                          busy: _busyProvider == AuthProviderType.tiktok,
                          onTap: () => _handleProvider(AuthProviderType.tiktok),
                        ),
                        const SizedBox(height: 12),
                        _OAuthProviderButton(
                          label: 'Continue with Facebook',
                          logo: const _FacebookBrandLogo(),
                          busy: _busyProvider == AuthProviderType.facebook,
                          onTap: () => _handleProvider(AuthProviderType.facebook),
                        ),
                        if (_notice != null) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: AppColors.control,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.divider),
                            ),
                            child: Text(
                              _notice!,
                              style: t.bodySmall?.copyWith(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OAuthProviderButton extends StatelessWidget {
  const _OAuthProviderButton({
    required this.label,
    required this.logo,
    required this.busy,
    required this.onTap,
  });

  final String label;
  final Widget logo;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: busy ? null : onTap,
      pressedScale: 0.98,
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.divider, width: 1.2),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox.square(
              dimension: 26,
              child: Center(
                child: busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : logo,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontSize: 14.5,
                      height: 1.0,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

/// Official 4-color Google "G" brand logo (`#4285F4`, `#EA4335`, `#FBBC05`, `#34A853`).
class _GoogleBrandLogo extends StatelessWidget {
  const _GoogleBrandLogo();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.square(
      dimension: 24,
      child: CustomPaint(
        painter: _GoogleLogoPainter(),
        willChange: false,
      ),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.39;
    final stroke = size.width * 0.19;
    final rect = Rect.fromCircle(center: c, radius: r);

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    canvas.drawArc(rect, -math.pi * 0.80, math.pi * 0.62, false, arcPaint(const Color(0xFFEA4335)));
    canvas.drawArc(rect, math.pi * 0.78, math.pi * 0.44, false, arcPaint(const Color(0xFFFBBC05)));
    canvas.drawArc(rect, math.pi * 0.18, math.pi * 0.62, false, arcPaint(const Color(0xFF34A853)));
    canvas.drawArc(rect, -math.pi * 0.04, math.pi * 0.28, false, arcPaint(const Color(0xFF4285F4)));

    canvas.drawLine(
      Offset(c.dx, c.dy),
      Offset(c.dx + r + stroke * 0.48, c.dy),
      Paint()
        ..color = const Color(0xFF4285F4)
        ..strokeWidth = stroke * 0.92
        ..strokeCap = StrokeCap.butt,
    );
  }

  @override
  bool shouldRepaint(_GoogleLogoPainter oldDelegate) => false;
}

/// Official colorful TikTok musical note logo with cyan (`#25F4EE`) and
/// magenta-red (`#FE2C55`) chromatic offset.
class _TikTokBrandLogo extends StatelessWidget {
  const _TikTokBrandLogo();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.square(
      dimension: 24,
      child: CustomPaint(
        painter: _TikTokLogoPainter(),
        willChange: false,
      ),
    );
  }
}

class _TikTokLogoPainter extends CustomPainter {
  const _TikTokLogoPainter();

  void _drawNote(Canvas canvas, Size size, Offset shift, Color color) {
    final w = size.width;
    final h = size.height;
    final stroke = w * 0.16;

    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.save();
    canvas.translate(shift.dx, shift.dy);

    final stem = Path()
      ..moveTo(w * 0.56, h * 0.16)
      ..lineTo(w * 0.56, h * 0.66);
    canvas.drawPath(stem, p);

    canvas.drawArc(
      Rect.fromLTWH(w * 0.56, h * 0.02, w * 0.30, h * 0.30),
      math.pi,
      -math.pi * 0.52,
      false,
      p,
    );

    canvas.drawArc(
      Rect.fromCircle(center: Offset(w * 0.39, h * 0.68), radius: w * 0.17),
      -math.pi * 0.55,
      math.pi * 1.55,
      false,
      p,
    );

    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    _drawNote(canvas, size, const Offset(-1.2, -1.0), const Color(0xFF25F4EE));
    _drawNote(canvas, size, const Offset(1.3, 1.0), const Color(0xFFFE2C55));
    _drawNote(canvas, size, Offset.zero, const Color(0xFF0F0F12));
  }

  @override
  bool shouldRepaint(_TikTokLogoPainter oldDelegate) => false;
}

/// Official Facebook vibrant blue circle logo (`#1877F2`) with crisp white `f`.
class _FacebookBrandLogo extends StatelessWidget {
  const _FacebookBrandLogo();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.square(
      dimension: 24,
      child: CustomPaint(
        painter: _FacebookLogoPainter(),
        willChange: false,
      ),
    );
  }
}

class _FacebookLogoPainter extends CustomPainter {
  const _FacebookLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = Offset(w / 2, h / 2);
    final r = w * 0.48;

    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF1877F2));

    final fPath = Path()
      ..moveTo(w * 0.58, h * 0.96)
      ..lineTo(w * 0.58, h * 0.60)
      ..lineTo(w * 0.70, h * 0.60)
      ..lineTo(w * 0.72, h * 0.47)
      ..lineTo(w * 0.58, h * 0.47)
      ..lineTo(w * 0.58, h * 0.39)
      ..quadraticBezierTo(w * 0.58, h * 0.33, w * 0.65, h * 0.33)
      ..lineTo(w * 0.73, h * 0.33)
      ..lineTo(w * 0.73, h * 0.21)
      ..quadraticBezierTo(w * 0.65, h * 0.20, w * 0.60, h * 0.20)
      ..quadraticBezierTo(w * 0.44, h * 0.20, w * 0.44, h * 0.37)
      ..lineTo(w * 0.44, h * 0.47)
      ..lineTo(w * 0.33, h * 0.47)
      ..lineTo(w * 0.33, h * 0.60)
      ..lineTo(w * 0.44, h * 0.60)
      ..lineTo(w * 0.44, h * 0.96)
      ..close();

    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
    canvas.drawPath(fPath, Paint()..color = const Color(0xFFFFFFFF));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FacebookLogoPainter oldDelegate) => false;
}
