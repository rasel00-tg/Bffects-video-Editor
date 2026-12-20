import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// Touch-like scroll behavior for the localhost preview so mouse dragging and
/// trackpad gestures behave identically to finger touch on Android.
class AndroidPreviewScrollBehavior extends MaterialScrollBehavior {
  const AndroidPreviewScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };

  @override
  TargetPlatform getPlatform(BuildContext context) => TargetPlatform.android;
}
