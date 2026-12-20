import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/constants/app_constants.dart';
import 'core/services/filmstrip_service.dart';
import 'core/services/local_storage_service.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/mobile_apk_preview_shell.dart';
import 'features/navigation/main_nav_shell.dart';
import 'shared/widgets/animated_white_bg.dart';

class BffectsApp extends ConsumerStatefulWidget {
  const BffectsApp({super.key});

  @override
  ConsumerState<BffectsApp> createState() => _BffectsAppState();
}

class _BffectsAppState extends ConsumerState<BffectsApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _warmUp());
  }

  /// Non-critical start-up work, scheduled after the first frame is on screen.
  void _warmUp() {
    unawaited(SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]));
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    unawaited(ref.read(localStorageServiceProvider).ensureInitialized());
    if (!kIsWeb) {
      // Disk-cache maintenance runs on a background isolate a little later so it
      // never competes with the dashboard's first data load.
      Future<void>.delayed(const Duration(seconds: 3), () {
        if (mounted) unawaited(ref.read(filmstripServiceProvider).prune());
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final baseTheme = AppTheme.light();
    final theme = kIsWeb
        ? baseTheme.copyWith(platform: TargetPlatform.android)
        : baseTheme;

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: theme,
      themeMode: ThemeMode.light,
      scrollBehavior: kIsWeb ? const AndroidPreviewScrollBehavior() : null,
      builder: (context, child) => Stack(
        fit: StackFit.expand,
        children: [
          const AnimatedWhiteBackground(),
          ?child,
        ],
      ),
      home: const MainNavShell(),
    );
  }
}
