/// Deterministic pseudo-random source. Every random choice in the game
/// goes through one of these, built from a visible seed.
class SeededRandom {
  SeededRandom(int seed) : _state = seed == 0 ? 0x6d2b79f5 : (seed & 0x7fffffff);

  int _state;

  /// Current seed value is not stored; callers keep the seed they passed in.
  int nextUint32() {
    // xorshift32
    var x = _state;
    x ^= (x << 13) & 0x7fffffff;
    x ^= x >> 17;
    x ^= (x << 5) & 0x7fffffff;
    _state = x & 0x7fffffff;
    if (_state == 0) _state = 0x6d2b79f5;
    return _state;
  }

  /// Integer in `0 .. max-1`.
  int nextInt(int max) {
    if (max <= 0) {
      throw ArgumentError.value(max, 'max', 'must be positive');
    }
    return nextUint32() % max;
  }

  double nextDouble() => nextUint32() / 0x80000000;

  bool nextBool() => nextInt(2) == 0;

  void shuffle<T>(List<T> list) {
    for (var i = list.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final tmp = list[i];
      list[i] = list[j];
      list[j] = tmp;
    }
  }

  T pick<T>(List<T> list) => list[nextInt(list.length)];
}

/// Mixes integers into one 31-bit seed. Same inputs always give the same seed.
int mixSeed(List<int> parts) {
  var h = 0x811c9dc5;
  for (final p in parts) {
    h ^= p & 0xffffffff;
    h = (h * 0x01000193) & 0xffffffff;
    h ^= h >> 13;
  }
  final mixed = h & 0x7fffffff;
  return mixed == 0 ? 1 : mixed;
}
