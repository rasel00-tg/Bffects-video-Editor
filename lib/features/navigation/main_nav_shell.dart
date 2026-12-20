import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/fixed_bottom_menu_bar.dart';
import '../history/history_screen.dart';
import '../home/presentation/home_screen.dart';
import '../profile/profile_screen.dart';
import '../templates/templates_screen.dart';

/// Main tab navigation shell with a fixed bottom menu bar (`মেনু`, `টেমপ্লেট`,
/// `হিস্ট্রি`, `প্রোফাইল`).
///
/// Uses a lazy-initialized [IndexedStack] wrapped in [RepaintBoundary] so tab
/// switching is instantaneous with zero flicker and never restarts the
/// underlying [AnimatedWhiteBackground]. Full-screen flows (`media_picker`,
/// `editor`, `export`) push onto the root [Navigator] and naturally cover the
/// bottom bar.
class MainNavShell extends StatefulWidget {
  const MainNavShell({super.key});

  @override
  State<MainNavShell> createState() => _MainNavShellState();
}

class _MainNavShellState extends State<MainNavShell> {
  int _index = 0;

  /// Tab 0 (`HomeScreen`) is mounted immediately; tabs 1–3 mount lazily on
  /// first selection and stay alive thereafter for zero-jank switching.
  final List<Widget?> _tabs = <Widget?>[
    const HomeScreen(),
    null,
    null,
    null,
  ];

  void _selectTab(int next) {
    if (next == _index) return;
    _tabs[next] ??= switch (next) {
      1 => const TemplatesScreen(),
      2 => const HistoryScreen(),
      3 => const ProfileScreen(),
      _ => const HomeScreen(),
    };
    setState(() => _index = next);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RepaintBoundary(
        child: IndexedStack(
          index: _index,
          children: [
            for (final tab in _tabs) tab ?? const SizedBox.shrink(),
          ],
        ),
      ),
      bottomNavigationBar: FixedBottomMenuBar(
        currentIndex: _index,
        onSelect: _selectTab,
      ),
    );
  }
}
