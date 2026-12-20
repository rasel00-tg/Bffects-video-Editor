import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../export/presentation/export_screen.dart';
import '../../media_picker/presentation/media_picker_screen.dart';
import '../../timeline/presentation/timeline_workspace.dart';
import '../application/editor_controller.dart';
import '../application/playback_engine.dart';
import '../domain/project_models.dart';
import 'widgets/editor_bottom_toolbar.dart';
import 'widgets/editor_top_bar.dart';
import 'widgets/preview_canvas.dart';

/// Main editor workspace. Scopes its own [EditorController] so closing the
/// screen cleanly tears down all editor state, timers, and video controllers.
class EditorScreen extends StatelessWidget {
  const EditorScreen({super.key, required this.initial});

  final ProjectDocument initial;

  static Future<void> open(BuildContext context, {required ProjectDocument initial}) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => EditorScreen(initial: initial)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: [
        editorControllerProvider.overrideWith(() => EditorController(initial)),
      ],
      child: const _EditorView(),
    );
  }
}

class _EditorView extends ConsumerStatefulWidget {
  const _EditorView();

  @override
  ConsumerState<_EditorView> createState() => _EditorViewState();
}

class _EditorViewState extends ConsumerState<_EditorView>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final PlaybackEngine _engine;
  final ValueNotifier<PreviewFrame> _frame = ValueNotifier(const PreviewFrame());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final ctrl = ref.read(editorControllerProvider.notifier);

    _engine = PlaybackEngine(
      onPlayheadChanged: (pos) => ctrl.playhead.value = pos,
      onPlayingChanged: (playing) => ctrl.isPlaying.value = playing,
      onFrameChanged: (frame) {
        if (mounted) _frame.value = frame;
      },
    )..attachTicker(this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = ref.read(editorControllerProvider);
      _engine.updateDocument(state.project, ctrl.playhead.value);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      unawaited(_engine.pause());
      unawaited(ref.read(editorControllerProvider.notifier).saveNow());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_engine.dispose());
    _frame.dispose();
    super.dispose();
  }

  Future<void> _closeAndSave() async {
    await _engine.pause();
    await ref.read(editorControllerProvider.notifier).saveNow();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _openExport() async {
    await _engine.pause();
    final ctrl = ref.read(editorControllerProvider.notifier);
    await ctrl.saveNow();
    if (!mounted) return;
    final project = ref.read(editorControllerProvider).project;
    await ExportScreen.open(context, project);
  }

  Future<void> _addMedia() async {
    await _engine.pause();
    if (!mounted) return;
    final clips = await MediaPickerScreen.open(context);
    if (clips == null || clips.isEmpty || !mounted) return;
    ref.read(editorControllerProvider.notifier).appendClips(clips);
  }

  void _showTrimHint() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Drag the white handles on either edge of the selected clip to trim.'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Keep PlaybackEngine in sync whenever project clips/settings mutate.
    ref.listen<ProjectDocument>(
      editorControllerProvider.select((s) => s.project),
      (prev, next) {
        final ctrl = ref.read(editorControllerProvider.notifier);
        _engine.updateDocument(next, ctrl.playhead.value);
      },
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_closeAndSave());
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          children: [
            EditorTopBar(
              onClose: _closeAndSave,
              onExport: _openExport,
            ),
            Expanded(
              flex: 52,
              child: PreviewCanvas(
                frameListenable: _frame,
                onTogglePlay: _engine.togglePlay,
              ),
            ),
            const Divider(height: 1),
            Expanded(
              flex: 38,
              child: TimelineWorkspace(
                onScrub: _engine.scrubTo,
                onAddMedia: _addMedia,
              ),
            ),
            EditorBottomToolbar(onShowTrimHint: _showTrimHint),
          ],
        ),
      ),
    );
  }
}
