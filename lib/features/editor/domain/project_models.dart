import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';

enum ClipType { video, image }

/// A single item on the main video track.
///
/// All time values on a clip are in *source* time except [duration], which is
/// the clip's length on the timeline after the speed factor is applied.
@immutable
class MediaClip {
  const MediaClip({
    required this.id,
    required this.type,
    required this.path,
    required this.sourceDuration,
    required this.inPoint,
    required this.outPoint,
    required this.width,
    required this.height,
    this.assetId,
    this.speed = 1.0,
    this.volume = 1.0,
    this.muted = false,
    this.hasAudio,
  });

  final String id;
  final ClipType type;

  /// Absolute local file path of the source media.
  final String path;

  /// Device gallery id, used to re-resolve [path] if the OS moved the file.
  final String? assetId;

  final Duration sourceDuration;
  final Duration inPoint;
  final Duration outPoint;
  final int width;
  final int height;

  /// Playback speed (0.5x – 4.0x).
  final double speed;

  /// Linear gain (0.0 – 2.0).
  final double volume;
  final bool muted;

  /// Whether the source contains an audio stream (`null` = not yet probed).
  final bool? hasAudio;

  bool get isVideo => type == ClipType.video;
  bool get isImage => type == ClipType.image;

  Duration get sourceSpan => outPoint - inPoint;

  Duration get duration =>
      Duration(microseconds: (sourceSpan.inMicroseconds / speed).round());

  double get effectiveVolume => muted ? 0 : volume;

  /// Maps a timeline offset inside this clip to a source position.
  Duration sourcePositionAt(Duration offsetInClip) =>
      inPoint + Duration(microseconds: (offsetInClip.inMicroseconds * speed).round());

  MediaClip copyWith({
    String? id,
    String? path,
    String? assetId,
    Duration? inPoint,
    Duration? outPoint,
    double? speed,
    double? volume,
    bool? muted,
    bool? hasAudio,
  }) {
    return MediaClip(
      id: id ?? this.id,
      type: type,
      path: path ?? this.path,
      assetId: assetId ?? this.assetId,
      sourceDuration: sourceDuration,
      inPoint: inPoint ?? this.inPoint,
      outPoint: outPoint ?? this.outPoint,
      width: width,
      height: height,
      speed: speed ?? this.speed,
      volume: volume ?? this.volume,
      muted: muted ?? this.muted,
      hasAudio: hasAudio ?? this.hasAudio,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'path': path,
        'assetId': assetId,
        'sourceUs': sourceDuration.inMicroseconds,
        'inUs': inPoint.inMicroseconds,
        'outUs': outPoint.inMicroseconds,
        'w': width,
        'h': height,
        'speed': speed,
        'volume': volume,
        'muted': muted,
        'hasAudio': hasAudio,
      };

  factory MediaClip.fromJson(Map<String, dynamic> j) => MediaClip(
        id: j['id'] as String,
        type: ClipType.values.firstWhere(
          (e) => e.name == j['type'],
          orElse: () => ClipType.video,
        ),
        path: j['path'] as String,
        assetId: j['assetId'] as String?,
        sourceDuration: Duration(microseconds: (j['sourceUs'] as num).toInt()),
        inPoint: Duration(microseconds: (j['inUs'] as num).toInt()),
        outPoint: Duration(microseconds: (j['outUs'] as num).toInt()),
        width: (j['w'] as num?)?.toInt() ?? 0,
        height: (j['h'] as num?)?.toInt() ?? 0,
        speed: (j['speed'] as num?)?.toDouble() ?? 1.0,
        volume: (j['volume'] as num?)?.toDouble() ?? 1.0,
        muted: j['muted'] as bool? ?? false,
        hasAudio: j['hasAudio'] as bool?,
      );
}

enum CanvasBackgroundType { color, blur }

@immutable
class CanvasBackground {
  const CanvasBackground({this.type = CanvasBackgroundType.color, this.color = 0xFF000000});

  final CanvasBackgroundType type;

  /// ARGB colour used when [type] is [CanvasBackgroundType.color].
  final int color;

  CanvasBackground copyWith({CanvasBackgroundType? type, int? color}) =>
      CanvasBackground(type: type ?? this.type, color: color ?? this.color);

  Map<String, dynamic> toJson() => {'type': type.name, 'color': color};

  factory CanvasBackground.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const CanvasBackground();
    return CanvasBackground(
      type: CanvasBackgroundType.values.firstWhere(
        (e) => e.name == j['type'],
        orElse: () => CanvasBackgroundType.color,
      ),
      color: (j['color'] as num?)?.toInt() ?? 0xFF000000,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CanvasBackground && other.type == type && other.color == color;

  @override
  int get hashCode => Object.hash(type, color);
}

/// The persisted editing document (a "draft").
@immutable
class ProjectDocument {
  const ProjectDocument({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.aspectRatio = CanvasAspectRatio.portrait9x16,
    this.resolution = ExportResolution.p1080,
    this.fps = ExportFps.fps30,
    this.background = const CanvasBackground(),
    this.clips = const [],
    this.coverPath,
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final CanvasAspectRatio aspectRatio;
  final ExportResolution resolution;
  final ExportFps fps;
  final CanvasBackground background;
  final List<MediaClip> clips;

  /// Optional cover frame (first filmstrip frame of the first clip).
  final String? coverPath;

  Duration get duration => clips.fold(Duration.zero, (sum, c) => sum + c.duration);

  ExportDimensions get dimensions => ExportDimensions.resolve(aspectRatio, resolution);

  /// Timeline start offset of the clip at [index].
  Duration startOf(int index) {
    var t = Duration.zero;
    for (var i = 0; i < index && i < clips.length; i++) {
      t += clips[i].duration;
    }
    return t;
  }

  int indexOfClip(String clipId) => clips.indexWhere((c) => c.id == clipId);

  /// Returns the clip index under timeline position [t] (last clip if past end).
  int indexAt(Duration t) {
    if (clips.isEmpty) return -1;
    var acc = Duration.zero;
    for (var i = 0; i < clips.length; i++) {
      acc += clips[i].duration;
      if (t < acc) return i;
    }
    return clips.length - 1;
  }

  ProjectDocument copyWith({
    String? id,
    String? name,
    DateTime? createdAt,
    DateTime? updatedAt,
    CanvasAspectRatio? aspectRatio,
    ExportResolution? resolution,
    ExportFps? fps,
    CanvasBackground? background,
    List<MediaClip>? clips,
    String? coverPath,
  }) {
    return ProjectDocument(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      resolution: resolution ?? this.resolution,
      fps: fps ?? this.fps,
      background: background ?? this.background,
      clips: clips ?? this.clips,
      coverPath: coverPath ?? this.coverPath,
    );
  }

  Map<String, dynamic> toJson() => {
        'v': 1,
        'id': id,
        'name': name,
        'createdAt': createdAt.millisecondsSinceEpoch,
        'updatedAt': updatedAt.millisecondsSinceEpoch,
        'ratio': aspectRatio.name,
        'resolution': resolution.name,
        'fps': fps.name,
        'background': background.toJson(),
        'clips': clips.map((c) => c.toJson()).toList(),
        'cover': coverPath,
      };

  factory ProjectDocument.fromJson(Map<String, dynamic> j) => ProjectDocument(
        id: j['id'] as String,
        name: j['name'] as String? ?? 'Untitled',
        createdAt: DateTime.fromMillisecondsSinceEpoch((j['createdAt'] as num).toInt()),
        updatedAt: DateTime.fromMillisecondsSinceEpoch((j['updatedAt'] as num).toInt()),
        aspectRatio: CanvasAspectRatio.fromName(j['ratio'] as String?),
        resolution: ExportResolution.fromName(j['resolution'] as String?),
        fps: ExportFps.fromName(j['fps'] as String?),
        background: CanvasBackground.fromJson(j['background'] as Map<String, dynamic>?),
        clips: ((j['clips'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(MediaClip.fromJson)
            .toList(growable: false),
        coverPath: j['cover'] as String?,
      );
}
