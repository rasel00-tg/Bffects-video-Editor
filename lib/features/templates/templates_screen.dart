import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/studio_icon.dart';
import '../../shared/widgets/studio_sheet.dart';

/// Isolated Templates tab shell — zero dummy templates or placeholder cards.
class TemplatesScreen extends StatelessWidget {
  const TemplatesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Text('Templates', style: t.headlineSmall),
            ),
            const Expanded(
              child: Center(
                child: EmptyState(
                  icon: StudioIcon(AppIcons.effects, size: 64),
                  title: 'No templates available yet',
                  message: 'Ready-to-use video templates will appear here once added.',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
