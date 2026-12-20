import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AuthProviderType {
  google('Google'),
  tiktok('TikTok'),
  facebook('Facebook');

  const AuthProviderType(this.label);

  final String label;
}

@immutable
class AuthState {
  const AuthState({
    this.isSignedIn = false,
    this.displayName,
    this.photoUrl,
    this.provider,
  });

  final bool isSignedIn;
  final String? displayName;
  final String? photoUrl;
  final AuthProviderType? provider;

  static const AuthState signedOut = AuthState();
}

@immutable
class AuthActionResult {
  const AuthActionResult({required this.success, this.message});

  final bool success;
  final String? message;
}

/// Clean, isolated OAuth state controller.
///
/// Defaults strictly to signed-out (`AuthState.signedOut`) with zero fake
/// accounts or placeholder users. Real OAuth provider adapters can be plugged
/// directly into [signInWithGoogle], [signInWithTikTok], and
/// [signInWithFacebook] without touching any UI widget.
class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() => AuthState.signedOut;

  Future<AuthActionResult> signInWithGoogle() =>
      _attemptOAuth(AuthProviderType.google);

  Future<AuthActionResult> signInWithTikTok() =>
      _attemptOAuth(AuthProviderType.tiktok);

  Future<AuthActionResult> signInWithFacebook() =>
      _attemptOAuth(AuthProviderType.facebook);

  Future<AuthActionResult> _attemptOAuth(AuthProviderType provider) async {
    // OAuth client credentials / native SDKs are not yet configured in this
    // environment. Return a clean notice rather than crashing or faking a user.
    return AuthActionResult(
      success: false,
      message: '${provider.label} Sign-In requires OAuth credentials to be configured for this build.',
    );
  }

  /// Applies a real authenticated session returned by an OAuth provider.
  void setAuthenticatedUser({
    required String displayName,
    required AuthProviderType provider,
    String? photoUrl,
  }) {
    final trimmed = displayName.trim();
    if (trimmed.isEmpty) return;
    state = AuthState(
      isSignedIn: true,
      displayName: trimmed,
      photoUrl: photoUrl,
      provider: provider,
    );
  }

  void signOut() {
    state = AuthState.signedOut;
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);
