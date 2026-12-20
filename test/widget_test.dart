import 'package:bffects_video_editor/core/constants/app_constants.dart';
import 'package:bffects_video_editor/core/services/video_export_service.dart';
import 'package:bffects_video_editor/core/theme/app_theme.dart';
import 'package:bffects_video_editor/core/utils/time_format.dart';
import 'package:bffects_video_editor/features/editor/domain/project_models.dart';
import 'package:bffects_video_editor/features/home/application/projects_controller.dart';
import 'package:bffects_video_editor/features/home/presentation/home_screen.dart';
import 'package:bffects_video_editor/features/navigation/main_nav_shell.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _EmptyProjectsController extends ProjectsController {
  @override
  Future<List<ProjectDocument>> build() async => const [];
}

void main() {
  test('TimeFormat formats clock and compact durations accurately', () {
    expect(TimeFormat.clock(const Duration(seconds: 65)), '01:05');
    expect(TimeFormat.clock(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
    expect(TimeFormat.compact(const Duration(milliseconds: 2500)), '2.5s');
  });

  test('ProjectDocument computes duration, indexAt, and round-trips JSON', () {
    final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);
    final doc = ProjectDocument(
      id: 'p1',
      name: 'My Cut',
      createdAt: now,
      updatedAt: now,
      aspectRatio: CanvasAspectRatio.portrait9x16,
      resolution: ExportResolution.p1080,
      fps: ExportFps.fps60,
      clips: const [
        MediaClip(
          id: 'c1',
          type: ClipType.video,
          path: '/tmp/a.mp4',
          sourceDuration: Duration(seconds: 10),
          inPoint: Duration(seconds: 2),
          outPoint: Duration(seconds: 6),
          width: 1080,
          height: 1920,
          speed: 2.0,
        ),
        MediaClip(
          id: 'c2',
          type: ClipType.image,
          path: '/tmp/b.jpg',
          sourceDuration: Duration(minutes: 10),
          inPoint: Duration.zero,
          outPoint: Duration(seconds: 3),
          width: 1080,
          height: 1920,
        ),
      ],
    );

    // Clip 1: 4s source @ 2x = 2s; Clip 2: 3s => 5s total.
    expect(doc.duration, const Duration(seconds: 5));
    expect(doc.indexAt(const Duration(seconds: 1)), 0);
    expect(doc.indexAt(const Duration(seconds: 3)), 1);

    final decoded = ProjectDocument.fromJson(doc.toJson());
    expect(decoded.id, doc.id);
    expect(decoded.clips.length, 2);
    expect(decoded.duration, doc.duration);
    expect(decoded.fps, ExportFps.fps60);
  });

  test('FfmpegCommandBuilder builds valid concat filter graph', () {
    final job = ExportJob(
      segments: const [
        ExportSegment(
          path: '/tmp/v1.mp4',
          isStill: false,
          inPoint: Duration(seconds: 1),
          outPoint: Duration(seconds: 5),
          speed: 2.0,
          volume: 1.5,
          hasAudio: true,
        ),
        ExportSegment(
          path: '/tmp/p1.jpg',
          isStill: true,
          inPoint: Duration.zero,
          outPoint: Duration(seconds: 3),
          speed: 1.0,
          volume: 0,
          hasAudio: false,
        ),
      ],
      width: 1080,
      height: 1920,
      fps: 30,
      backgroundColor: 0xFF000000,
      blurBackground: true,
    );

    final args = FfmpegCommandBuilder(job).build(
      outputPath: '/tmp/out.mp4',
      encoder: 'libx264',
    );
    final filterIdx = args.indexOf('-filter_complex');
    expect(filterIdx, isNonNegative);
    final graph = args[filterIdx + 1];
    expect(graph, contains('boxblur=24:2'));
    expect(graph, contains('atempo=2.0000'));
    expect(graph, contains('volume=1.500'));
    expect(graph, contains('concat=n=2:v=1:a=1[outv][outa]'));
    expect(args.last, '/tmp/out.mp4');
  });

  testWidgets('HomeScreen renders clean empty state with zero dummy data', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          projectsProvider.overrideWith(_EmptyProjectsController.new),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('New Project'), findsOneWidget);
    expect(find.text('My Projects'), findsOneWidget);
    expect(find.text('No projects yet'), findsOneWidget);
  });

  testWidgets('MainNavShell renders 4 English tabs, Sign In modal, and Policies', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          projectsProvider.overrideWith(_EmptyProjectsController.new),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const MainNavShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Menu'), findsOneWidget);
    expect(find.text('Templates'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);

    await tester.tap(find.text('Templates'));
    await tester.pumpAndSettle();
    expect(find.text('No templates available yet'), findsOneWidget);

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('No recent activity'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Terms & Policy'), findsOneWidget);

    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to Bffects'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Continue with TikTok'), findsOneWidget);
    expect(find.text('Continue with Facebook'), findsOneWidget);

    // Close centered Sign In dialog and open Terms & Policy.
    Navigator.of(tester.element(find.text('Continue with Google'))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Terms & Policy'));
    await tester.pumpAndSettle();
    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(find.text('Creator Policy'), findsOneWidget);
    expect(find.text('Community Guidelines'), findsOneWidget);
  });
}
