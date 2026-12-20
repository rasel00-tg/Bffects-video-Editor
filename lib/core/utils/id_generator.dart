import 'dart:math';

/// Collision-resistant local ids (time-ordered prefix + random suffix).
abstract final class IdGenerator {
  static final Random _random = Random.secure();
  static int _counter = 0;

  static String next() {
    final time = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    _counter = (_counter + 1) & 0xFFFF;
    final rand = _random.nextInt(1 << 32).toRadixString(36).padLeft(7, '0');
    return '$time${_counter.toRadixString(36)}$rand';
  }
}
