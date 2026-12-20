/// Canvas aspect ratios supported by the editor.
enum CanvasAspectRatio {
  portrait9x16('9:16', 9, 16),
  landscape16x9('16:9', 16, 9),
  square1x1('1:1', 1, 1),
  portrait4x5('4:5', 4, 5);

  const CanvasAspectRatio(this.label, this.widthUnits, this.heightUnits);

  final String label;
  final int widthUnits;
  final int heightUnits;

  double get value => widthUnits / heightUnits;

  static CanvasAspectRatio fromName(String? name) => CanvasAspectRatio.values
      .firstWhere((e) => e.name == name, orElse: () => CanvasAspectRatio.portrait9x16);
}

/// Output resolution presets. [shortSide] is applied to the canvas' shorter
/// edge; the longer edge is derived from the aspect ratio.
enum ExportResolution {
  p720('720p', 720),
  p1080('1080p', 1080);

  const ExportResolution(this.label, this.shortSide);

  final String label;
  final int shortSide;

  static ExportResolution fromName(String? name) => ExportResolution.values
      .firstWhere((e) => e.name == name, orElse: () => ExportResolution.p1080);
}

enum ExportFps {
  fps30('30fps', 30),
  fps60('60fps', 60);

  const ExportFps(this.label, this.value);

  final String label;
  final int value;

  static ExportFps fromName(String? name) =>
      ExportFps.values.firstWhere((e) => e.name == name, orElse: () => ExportFps.fps30);
}

/// Resolved pixel size of an export for a given ratio + resolution.
class ExportDimensions {
  const ExportDimensions(this.width, this.height);

  factory ExportDimensions.resolve(CanvasAspectRatio ratio, ExportResolution res) {
    final short = res.shortSide;
    int even(double v) {
      final r = v.round();
      return r.isEven ? r : r + 1;
    }

    if (ratio.widthUnits <= ratio.heightUnits) {
      return ExportDimensions(short, even(short * ratio.heightUnits / ratio.widthUnits));
    }
    return ExportDimensions(even(short * ratio.widthUnits / ratio.heightUnits), short);
  }

  final int width;
  final int height;
}

abstract final class AppConstants {
  static const String appName = 'Bffects';
  static const String galleryAlbum = 'Bffects';

  /// Default on-timeline length for still images.
  static const Duration defaultImageDuration = Duration(seconds: 3);

  /// Upper bound for a still image's stretched duration.
  static const Duration maxImageDuration = Duration(minutes: 10);

  /// Shortest clip a trim or split may produce.
  static const Duration minClipDuration = Duration(milliseconds: 100);

  static const double minSpeed = 0.5;
  static const double maxSpeed = 4.0;
  static const double maxVolume = 2.0;

  static const int undoLimit = 60;

  /// Timeline zoom limits (logical pixels per second).
  static const double minPixelsPerSecond = 8;
  static const double maxPixelsPerSecond = 600;
  static const double defaultPixelsPerSecond = 64;

  static const double mainTrackHeight = 56;
  static const double overlayTrackHeight = 34;

  /// Filmstrip extraction density.
  static const int filmstripFramesMin = 6;
  static const int filmstripFramesMax = 90;
  static const int filmstripFrameHeight = 112;

  /// Thumbnail cache budgets.
  static const int memoryImageCacheEntries = 220;
  static const int diskCacheMaxBytes = 300 * 1024 * 1024;

  static const String projectsBox = 'projects_v1';
}
