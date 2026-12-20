import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/theme/app_theme.dart';

/// Entry point kept deliberately minimal: no awaits before [runApp] so the
/// first frame is produced as fast as possible. Storage, cache pruning and
/// other warm-ups are deferred until after the first frame (see [BffectsApp]).
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(AppTheme.overlayStyle);
  runApp(const ProviderScope(child: BffectsApp()));
}
