/// Timecode formatting helpers used across preview, timeline and dashboard.
abstract final class TimeFormat {
  /// `mm:ss` (or `h:mm:ss` beyond an hour).
  static String clock(Duration d) {
    final totalSeconds = d.inMilliseconds ~/ 1000;
    final h = totalSeconds ~/ 3600;
    final m = (totalSeconds % 3600) ~/ 60;
    final s = totalSeconds % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
  }

  /// Compact seconds label used on clip badges, e.g. `3.2s`, `1:04`.
  static String compact(Duration d) {
    final ms = d.inMilliseconds;
    if (ms < 60000) return '${(ms / 1000).toStringAsFixed(1)}s';
    return clock(d);
  }

  /// Ruler labels: frame precision when zoomed in, seconds otherwise.
  static String ruler(Duration d, {required bool showFrames, int fps = 30}) {
    if (!showFrames) return clock(d);
    final frame = ((d.inMilliseconds % 1000) * fps / 1000).floor();
    if (frame == 0) return clock(d);
    return '${frame}f';
  }

  static String relativeDate(DateTime date, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    final diff = ref.difference(date);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes} min ago';
    if (diff.inDays < 1) return '${diff.inHours} h ago';
    if (diff.inDays < 7) return '${diff.inDays} d ago';
    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    return '$dd/$mm/${date.year}';
  }
}

/// Converts between [Duration] and seconds without precision surprises.
extension DurationMath on Duration {
  double get inSecondsDouble => inMicroseconds / Duration.microsecondsPerSecond;

  Duration clamp(Duration min, Duration max) {
    if (this < min) return min;
    if (this > max) return max;
    return this;
  }
}

Duration secondsToDuration(double seconds) =>
    Duration(microseconds: (seconds * Duration.microsecondsPerSecond).round());
