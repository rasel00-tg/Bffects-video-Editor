import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/haptics.dart';
import '../../shared/widgets/buttons.dart';
import '../../shared/widgets/studio_icon.dart';
import 'auth_controller.dart';
import 'terms_policy/terms_policy_screen.dart';
import 'widgets/sign_in_dialog.dart';

/// Profile tab:
/// - Top centered circular avatar with dead-centered `assets/icons/applogo.png`
///   fallback.
/// - Clean, straight, centered "Sign in" pill button when signed out (no
///   placeholder username), automatically hidden when signed in.
/// - Elevated "Terms & Policy" menu card opening the English policy screens.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  static const _termsIcon = StudioIconSpec(
    Icons.policy_rounded,
    [Color(0xFF00C6FF), Color(0xFF7C3AED)],
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final t = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          children: [
            Text('Profile', style: t.headlineSmall),
            const SizedBox(height: 28),
            // Centered circular profile avatar + auth action / real name.
            Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _ProfileAvatar(photoUrl: auth.isSignedIn ? auth.photoUrl : null),
                const SizedBox(height: 18),
                if (!auth.isSignedIn)
                  Center(
                    child: _SignInPillButton(
                      onTap: () => showSignInDialog(context),
                    ),
                  )
                else ...[
                  Text(
                    auth.displayName ?? '',
                    style: t.titleLarge?.copyWith(color: AppColors.textPrimary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () {
                      Haptics.selection();
                      ref.read(authControllerProvider.notifier).signOut();
                    },
                    child: const Text('Sign out'),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 30),
            // Terms & Policy entry card.
            RepaintBoundary(
              child: Pressable(
                onTap: () {
                  Haptics.selection();
                  TermsPolicyScreen.open(context);
                },
                pressedScale: 0.98,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.divider),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0D000000),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      const StudioIcon(_termsIcon, size: 42),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'Terms & Policy',
                          style: t.titleMedium?.copyWith(color: AppColors.textPrimary),
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: AppColors.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Crisp, single-line centered "Sign in" pill button with zero baseline push.
class _SignInPillButton extends StatelessWidget {
  const _SignInPillButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      pressedScale: 0.96,
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 32),
        decoration: BoxDecoration(
          gradient: AppColors.accentGradient,
          borderRadius: BorderRadius.circular(23),
          boxShadow: const [
            BoxShadow(
              color: Color(0x2E00B4E6),
              blurRadius: 14,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: const Center(
          widthFactor: 1.0,
          child: Text(
            'Sign in',
            maxLines: 1,
            softWrap: false,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              height: 1.0,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileAvatar extends StatelessWidget {
  const _ProfileAvatar({this.photoUrl});

  final String? photoUrl;

  static const double _size = 96;

  Widget _fallbackLogo() {
    return Center(
      child: Image.asset(
        'assets/icons/applogo.png',
        width: _size,
        height: _size,
        alignment: Alignment.center,
        fit: BoxFit.contain,
        cacheWidth: 256,
        cacheHeight: 256,
        gaplessPlayback: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = photoUrl;
    return RepaintBoundary(
      child: Container(
        width: _size + 6,
        height: _size + 6,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.surface,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.divider, width: 1.5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x14000000),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: SizedBox.square(
          dimension: _size,
          child: ClipOval(
            child: ColoredBox(
              color: AppColors.surface,
              child: url != null && url.isNotEmpty
                  ? Image.network(
                      url,
                      width: _size,
                      height: _size,
                      alignment: Alignment.center,
                      fit: BoxFit.cover,
                      cacheWidth: 256,
                      cacheHeight: 256,
                      errorBuilder: (_, _, _) => _fallbackLogo(),
                    )
                  : _fallbackLogo(),
            ),
          ),
        ),
      ),
    );
  }
}
