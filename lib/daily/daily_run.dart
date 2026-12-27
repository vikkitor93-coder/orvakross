import '../core/game_config.dart';
import '../core/seeded_random.dart';
import '../game/match.dart';
import '../game/scoring.dart';
import '../puzzle/puzzle.dart';

/// One solo daily attempt. Correct letters lock on submit. The clock is stored
/// so a resume keeps the same elapsed time.
class DailyRun {
  DailyRun({
    required this.dateKey,
    required this.seed,
    required this.language,
    required this.difficulty,
    required this.puzzle,
    required this.locked,
    required this.rack,
    required this.bag,
    required this.pending,
    required this.elapsedMs,
    required this.runningSinceMs,
    required this.finished,
    required this.hintsLeft,
  });

  final String dateKey;
  final int seed;
  final String language;
  final int difficulty;
  final Puzzle puzzle;
  final Set<String> locked;
  final List<Tile> rack;
  final List<Tile> bag;
  final Map<String, int> pending;
  int elapsedMs;
  int? runningSinceMs;
  bool finished;
  int hintsLeft;

  final Map<int, Tile> pendingTiles = {};

  factory DailyRun.start({
    required String dateKey,
    required Puzzle puzzle,
    required int difficulty,
    int nowMs = 0,
  }) {
    final locked = <String>{
      for (final cell in puzzle.starters) cellKey(cell[0], cell[1]),
    };
    final letters = <String>[];
    for (final pos in puzzle.letterCells) {
      if (locked.contains(cellKey(pos[0], pos[1]))) continue;
      letters.add(puzzle.cellAt(pos[0], pos[1]).solution!);
    }
    final rng = SeededRandom(mixSeed([puzzle.seed, 17]));
    rng.shuffle(letters);
    var nextId = 1;
    final bag = <Tile>[
      for (final letter in letters) Tile(nextId++, letter),
    ];
    final rack = <Tile>[];
    while (rack.length < GameConfig.rackSize && bag.isNotEmpty) {
      rack.add(bag.removeLast().withSlot(_freeSlot(rack)));
    }
    return DailyRun(
      dateKey: dateKey,
      seed: puzzle.seed,
      language: puzzle.language,
      difficulty: difficulty,
      puzzle: puzzle,
      locked: locked,
      rack: rack,
      bag: bag,
      pending: {},
      elapsedMs: 0,
      runningSinceMs: nowMs == 0 ? null : nowMs,
      finished: _boardFull(puzzle, locked),
      hintsLeft: GameConfig.startingHints,
    );
  }

  bool isLocked(int col, int row) => locked.contains(cellKey(col, row));

  bool isPending(int col, int row) => pending.containsKey(cellKey(col, row));

  String? shownLetter(int col, int row) {
    final cell = puzzle.cellAt(col, row);
    if (cell.kind != CellKind.letter) return null;
    if (isLocked(col, row)) return cell.solution;
    final tileId = pending[cellKey(col, row)];
    if (tileId == null) return null;
    return pendingTiles[tileId]?.letter;
  }

  Tile? tileById(int id) {
    for (final tile in [...rack, ...bag]) {
      if (tile.id == id) return tile;
    }
    return pendingTiles[id];
  }

  bool placeFromRack(int tileId, int col, int row) {
    if (finished) return false;
    if (!puzzle.inBounds(col, row)) return false;
    final cell = puzzle.cellAt(col, row);
    if (cell.kind != CellKind.letter) return false;
    if (isLocked(col, row) || isPending(col, row)) return false;
    final index = rack.indexWhere((t) => t.id == tileId);
    if (index < 0) return false;
    final tile = rack[index];
    if (tile.letter != cell.solution) return false;
    rack.removeAt(index);
    pending[cellKey(col, row)] = tile.id;
    pendingTiles[tile.id] = tile.slot >= 0 ? tile : tile.withSlot(index);
    return true;
  }

  bool returnPending(int col, int row) {
    if (finished) return false;
    final key = cellKey(col, row);
    final tileId = pending.remove(key);
    if (tileId == null) return false;
    final tile = pendingTiles.remove(tileId);
    if (tile == null) return false;
    final slot = tile.slot >= 0 && rack.every((t) => t.slot != tile.slot)
        ? tile.slot
        : _freeSlot(rack);
    rack.add(tile.withSlot(slot));
    return true;
  }

  bool submit() {
    if (finished || pending.isEmpty) return false;
    locked.addAll(pending.keys);
    pending.clear();
    pendingTiles.clear();
    _refill();
    if (_boardFull(puzzle, locked)) finished = true;
    return true;
  }

  List<List<int>> hintCells() {
    if (finished || hintsLeft <= 0) return const [];
    hintsLeft--;
    final letters = rack.map((t) => t.letter).toSet();
    final cells = <List<int>>[];
    for (final pos in puzzle.letterCells) {
      if (isLocked(pos[0], pos[1]) || isPending(pos[0], pos[1])) continue;
      final solution = puzzle.cellAt(pos[0], pos[1]).solution;
      if (solution != null && letters.contains(solution)) cells.add([pos[0], pos[1]]);
    }
    return cells;
  }

  int elapsedAt(int nowMs) {
    if (finished || runningSinceMs == null) return elapsedMs;
    final extra = nowMs - runningSinceMs!;
    return elapsedMs + (extra < 0 ? 0 : extra);
  }

  void pause(int nowMs) {
    elapsedMs = elapsedAt(nowMs);
    runningSinceMs = null;
  }

  void resumeClock(int nowMs) {
    if (finished) return;
    runningSinceMs ??= nowMs;
  }

  void markFinished(int nowMs) {
    pause(nowMs);
    finished = true;
  }

  void _refill() {
    while (rack.length < GameConfig.rackSize && bag.isNotEmpty) {
      rack.add(bag.removeLast().withSlot(_freeSlot(rack)));
    }
  }

  static int _freeSlot(List<Tile> rack) {
    final used = {for (final tile in rack) tile.slot};
    for (var slot = 0; slot < GameConfig.rackSize; slot++) {
      if (!used.contains(slot)) return slot;
    }
    return rack.length;
  }

  static bool _boardFull(Puzzle puzzle, Set<String> locked) {
    for (final pos in puzzle.letterCells) {
      if (!locked.contains(cellKey(pos[0], pos[1]))) return false;
    }
    return true;
  }

  Map<String, Object?> toJson() => {
        'dateKey': dateKey,
        'seed': seed,
        'language': language,
        'difficulty': difficulty,
        'puzzle': puzzle.toJson(),
        'locked': locked.toList(),
        'rack': rack.map((t) => t.toJson()).toList(),
        'bag': bag.map((t) => t.toJson()).toList(),
        'pending': pending,
        'pendingTiles': pendingTiles.values.map((t) => t.toJson()).toList(),
        'elapsedMs': elapsedMs,
        'runningSinceMs': runningSinceMs,
        'finished': finished,
        'hintsLeft': hintsLeft,
      };

  static DailyRun fromJson(Map<String, Object?> json) {
    final pendingRaw = Map<String, Object?>.from(json['pending'] as Map? ?? {});
    final run = DailyRun(
      dateKey: json['dateKey'] as String? ?? '',
      seed: json['seed'] as int? ?? 0,
      language: json['language'] as String? ?? 'is',
      difficulty: json['difficulty'] as int? ?? 2,
      puzzle: Puzzle.fromJson(Map<String, Object?>.from(json['puzzle'] as Map)),
      locked: {...((json['locked'] as List?) ?? const []).map((e) => e.toString())},
      rack: _tiles(json['rack']),
      bag: _tiles(json['bag']),
      pending: pendingRaw.map((k, v) => MapEntry(k, v as int)),
      elapsedMs: json['elapsedMs'] as int? ?? 0,
      runningSinceMs: json['runningSinceMs'] as int?,
      finished: json['finished'] as bool? ?? false,
      hintsLeft: json['hintsLeft'] as int? ?? GameConfig.startingHints,
    );
    for (final tile in _tiles(json['pendingTiles'])) {
      run.pendingTiles[tile.id] = tile;
    }
    return run;
  }

  static List<Tile> _tiles(Object? raw) => ((raw as List?) ?? const [])
      .map((e) => Tile.fromJson(Map<String, Object?>.from(e as Map)))
      .toList();
}
