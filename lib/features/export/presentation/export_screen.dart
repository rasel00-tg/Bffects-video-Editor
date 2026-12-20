import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../shared/widgets/buttons.dart';
import '../../editor/domain/project_models.dart';
import '../application/export_controller.dart';

/// Full-screen export progress modal with live percentage, cancel support,
/// and automatic save-to-gallery confirmation.
class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key, required this.project});

  final ProjectDocument project;

  static Future<void> open(BuildContext context, ProjectDocument project) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ExportScreen(project: project),
      ),
    );
  }

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  late final ExportSessionController _controller = createExportSession(ref, widget.project);

  @override
  void initState() {
    super.initState();
    _controller.start();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleCancel() async {
    Haptics.light();
    await _controller.cancel();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final dims = widget.project.dimensions;
    final t = Theme.of(context).textTheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final phase = _controller.state.value.phase;
        if (phase == ExportPhase.rendering || phase == ExportPhase.preparing) {
          await _handleCancel();
        } else if (mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(
            '${widget.project.resolution.label} · ${widget.project.fps.label} · '
            '${dims.width}×${dims.height}',
            style: t.titleSmall?.copyWith(color: AppColors.textSecondary),
          ),
          centerTitle: true,
        ),
        body: SafeArea(
          child: ValueListenableBuilder<ExportState>(
            valueListenable: _controller.state,
            builder: (context, s, _) {
              final pct = (s.progress * 100).round().clamp(0, 100);
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _ProgressIndicatorRing(state: s, percent: pct),
                    const SizedBox(height: 28),
                    Text(
                      _headlineFor(s.phase),
                      style: t.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _subtitleFor(s),
                      style: t.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 36),
                    _ActionSlot(
                      state: s,
                      onCancel: _handleCancel,
                      onRetry: () {
                        Haptics.light();
                        _controller.start();
                      },
                      onDone: () {
                        Haptics.selection();
                        Navigator.of(context).pop();
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  String _headlineFor(ExportPhase phase) => switch (phase) {
        ExportPhase.preparing => 'Preparing export…',
        ExportPhase.rendering => 'Exporting video',
        ExportPhase.saving => 'Saving to gallery…',
        ExportPhase.done => 'Saved to Gallery',
        ExportPhase.cancelled => 'Export cancelled',
        ExportPhase.error => 'Export failed',
      };

  String _subtitleFor(ExportState s) => switch (s.phase) {
        ExportPhase.preparing => 'Checking media streams and configuring encoder',
        ExportPhase.rendering => 'Keep the app open while your video renders.',
        ExportPhase.saving => 'Adding finished MP4 to your Bffects album.',
        ExportPhase.done => 'Your video is ready in your device gallery.',
        ExportPhase.cancelled => 'No partial file was saved.',
        ExportPhase.error => s.errorMessage ?? 'An unexpected error occurred.',
      };
}

class _ProgressIndicatorRing extends StatelessWidget {
  const _ProgressIndicatorRing({required this.state, required this.percent});

  final ExportState state;
  final int percent;

  @override
  Widget build(BuildContext context) {
    final color = switch (state.phase) {
      ExportPhase.done => AppColors.success,
      ExportPhase.error => AppColors.danger,
      ExportPhase.cancelled => AppColors.textMuted,
      _ => AppColors.primary,
    };

    return SizedBox(
      width: 148,
      height: 148,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: state.phase == ExportPhase.preparing || state.phase == ExportPhase.saving
                  ? null
                  : (state.phase == ExportPhase.done ? 1.0 : state.progress),
              strokeWidth: 7,
              backgroundColor: AppColors.control,
              valueColor: AlwaysStoppedAnimation<Color>(color),
              strokeCap: StrokeCap.round,
            ),
          ),
          if (state.phase == ExportPhase.done)
            const Icon(Icons.check_rounded, size: 54, color: AppColors.success)
          else if (state.phase == ExportPhase.error)
            const Icon(Icons.error_outline_rounded, size: 50, color: AppColors.danger)
          else
            Text(
              '$percent%',
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
            ),
        ],
      ),
    );
  }
}

class _ActionSlot extends StatelessWidget {
  const _ActionSlot({
    required this.state,
    required this.onCancel,
    required this.onRetry,
    required this.onDone,
  });

  final ExportState state;
  final VoidCallback onCancel;
  final VoidCallback onRetry;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return switch (state.phase) {
      ExportPhase.preparing || ExportPhase.rendering => TextButton.icon(
          onPressed: onCancel,
          icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary),
          label: const Text(
            'Cancel Export',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      ExportPhase.saving => const SizedBox.shrink(),
      ExportPhase.done => AccentButton(
          label: 'Done',
          icon: Icons.check_rounded,
          onPressed: onDone,
        ),
      ExportPhase.cancelled => AccentButton(
          label: 'Back to Editor',
          onPressed: onDone,
        ),
      ExportPhase.error => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(onPressed: onDone, child: const Text('Close')),
            const SizedBox(width: 12),
            AccentButton(
              label: 'Retry',
              icon: Icons.refresh_rounded,
              onPressed: onRetry,
            ),
          ],
        ),
    };
  }
}
