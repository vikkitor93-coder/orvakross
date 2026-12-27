import '../core/game_config.dart';
import '../core/seeded_random.dart';
import '../puzzle/puzzle.dart';
import 'scoring.dart';

class Tile {
  Tile(this.id, this.letter, [this.slot = -1]);

  final int id;
  final String letter;

  /// Rack position, 0 to 4. A placed tile keeps this slot so it can return there.
  final int slot;

  Tile withSlot(int slot) => Tile(id, letter, slot);

  Map<String, Object?> toJson() => {
        'id': id,
        'letter': letter,
        if (slot >= 0) 'slot': slot,
      };

  static Tile fromJson(Map<String, Object?> json) => Tile(
        json['id'] as int,
        json['letter'] as String,
        json['slot'] as int? ?? -1,
      );
}

enum MatchMode { quick, campaign, daily }

/// One duel. All randomness comes from [seed].
class MatchState {
  MatchState({
    required this.id,
    required this.mode,
    required this.seed,
    required this.puzzle,
    required this.strength,
    required this.playerRack,
    required this.opponentRack,
    required this.bag,
    required this.locked,
    required this.pending,
    required this.playerScore,
    required this.opponentScore,
    required this.playerTurn,
    required this.hintsLeft,
    required this.turnNumber,
    required this.finished,
    required this.pack,
    required this.level,
    required this.dailyKey,
    required this.consecutivePasses,
  });

  final String id;
  final MatchMode mode;
  final int seed;
  final Puzzle puzzle;
  final OpponentStrength strength;

  final List<Tile> playerRack;
  final List<Tile> opponentRack;
  final List<Tile> bag;

  /// Locked cells, including starters, as `col,row`.
  final Set<String> locked;

  /// Tiles placed this turn and not yet submitted. Cell key to tile id.
  final Map<String, int> pending;

  int playerScore;
  int opponentScore;
  bool playerTurn;
  int hintsLeft;
  int turnNumber;
  bool finished;
  final int? pack;
  final int? level;
  final String? dailyKey;
  int consecutivePasses;

  factory MatchState.start({
    required String id,
    required MatchMode mode,
    required int seed,
    required Puzzle puzzle,
    required OpponentStrength strength,
    int? pack,
    int? level,
    String? dailyKey,
  }) {
    final locked = <String>{
      for (final cell in puzzle.starters) cellKey(cell[0], cell[1]),
    };
    final letters = <String>[];
    for (final pos in puzzle.letterCells) {
      if (locked.contains(cellKey(pos[0], pos[1]))) continue;
      letters.add(puzzle.cellAt(pos[0], pos[1]).solution!);
    }
    final rng = SeededRandom(mixSeed([seed, 17]));
    rng.shuffle(letters);
    var nextId = 1;
    final bag = <Tile>[
      for (final letter in letters) Tile(nextId++, letter),
    ];
    final playerRack = <Tile>[];
    final opponentRack = <Tile>[];
    void draw(List<Tile> rack) {
      while (rack.length < GameConfig.rackSize && bag.isNotEmpty) {
        rack.add(bag.removeLast().withSlot(_freeSlot(rack)));
      }
    }

    draw(playerRack);
    draw(opponentRack);

    return MatchState(
      id: id,
      mode: mode,
      seed: seed,
      puzzle: puzzle,
      strength: strength,
      playerRack: playerRack,
      opponentRack: opponentRack,
      bag: bag,
      locked: locked,
      pending: {},
      playerScore: 0,
      opponentScore: 0,
      playerTurn: true,
      hintsLeft: hintsFor(strength),
      turnNumber: 1,
      finished: _boardFull(puzzle, locked),
      pack: pack,
      level: level,
      dailyKey: dailyKey,
      consecutivePasses: 0,
    );
  }

  List<Tile> rackFor({required bool player}) =>
      player ? playerRack : opponentRack;

  Tile? tileById(int id) {
    for (final tile in [...playerRack, ...opponentRack, ...bag]) {
      if (tile.id == id) return tile;
    }
    for (final entry in pending.entries) {
      if (entry.value == id) {
        // Pending tiles stay on the active rack list until submit? They are
        // removed from the rack when placed. Look through a side table.
      }
    }
    return _pendingTiles[id];
  }

  final Map<int, Tile> _pendingTiles = {};

  bool isLocked(int col, int row) => locked.contains(cellKey(col, row));

  bool isPending(int col, int row) => pending.containsKey(cellKey(col, row));

  String? shownLetter(int col, int row) {
    final cell = puzzle.cellAt(col, row);
    if (cell.kind != CellKind.letter) return null;
    if (isLocked(col, row)) return cell.solution;
    final tileId = pending[cellKey(col, row)];
    if (tileId == null) return null;
    return _pendingTiles[tileId]?.letter;
  }

  /// Places a rack tile. Returns false and leaves the rack unchanged when the
  /// letter is wrong or the cell is not free.
  bool placeFromRack(int tileId, int col, int row) {
    if (finished || !playerTurn) return false;
    return _place(playerRack, tileId, col, row);
  }

  bool opponentPlace(int tileId, int col, int row) {
    if (finished || playerTurn) return false;
    return _place(opponentRack, tileId, col, row);
  }

  bool _place(List<Tile> rack, int tileId, int col, int row) {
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
    _pendingTiles[tile.id] = tile.slot >= 0 ? tile : tile.withSlot(index);
    return true;
  }

  /// Returns a pending tile to the active rack.
  bool returnPending(int col, int row) {
    if (finished) return false;
    final key = cellKey(col, row);
    final tileId = pending.remove(key);
    if (tileId == null) return false;
    final tile = _pendingTiles.remove(tileId);
    if (tile == null) return false;
    final rack = rackFor(player: playerTurn);
    final slot = tile.slot >= 0 && rack.every((t) => t.slot != tile.slot)
        ? tile.slot
        : _freeSlot(rack);
    rack.add(tile.withSlot(slot));
    return true;
  }

  ScoreResult? submit() {
    if (finished || pending.isEmpty) return null;
    final placed = <List<int>>[];
    for (final key in pending.keys) {
      final parts = key.split(',');
      placed.add([int.parse(parts[0]), int.parse(parts[1])]);
    }
    final rackBefore = rackFor(player: playerTurn).length + pending.length;
    final result = scoreTurn(
      puzzle: puzzle,
      lockedBefore: {...locked},
      placed: placed,
      rackSizeBefore: rackBefore,
    );
    locked.addAll(pending.keys);
    pending.clear();
    _pendingTiles.clear();
    if (playerTurn) {
      playerScore += result.total;
    } else {
      opponentScore += result.total;
    }
    _refill(rackFor(player: playerTurn));
    consecutivePasses = 0;
    _endTurn();
    return result;
  }

  void pass() {
    if (finished || pending.isNotEmpty) return;
    consecutivePasses++;
    _endTurn();
  }

  /// Swaps up to 5 rack tiles and ends the turn. Pending tiles must be cleared first.
  bool swap(List<int> tileIds) {
    if (finished || pending.isNotEmpty) return false;
    if (tileIds.isEmpty || tileIds.length > GameConfig.rackSize) return false;
    final rack = rackFor(player: playerTurn);
    final moving = <Tile>[];
    for (final id in tileIds) {
      final index = rack.indexWhere((t) => t.id == id);
      if (index < 0) return false;
      moving.add(rack[index]);
    }
    for (final tile in moving) {
      rack.remove(tile);
      bag.insert(0, tile);
    }
    final rng = SeededRandom(mixSeed([seed, turnNumber, 91]));
    rng.shuffle(bag);
    _refill(rack);
    consecutivePasses = 0;
    _endTurn();
    return true;
  }

  /// Cells where a rack letter could be placed. Spends one hint for the player.
  List<List<int>> hintCells({bool spend = true}) {
    if (spend) {
      if (!playerTurn || hintsLeft <= 0) return const [];
      hintsLeft--;
    }
    final letters = rackFor(player: playerTurn).map((t) => t.letter).toSet();
    final cells = <List<int>>[];
    for (final pos in puzzle.letterCells) {
      final col = pos[0];
      final row = pos[1];
      if (isLocked(col, row) || isPending(col, row)) continue;
      final solution = puzzle.cellAt(col, row).solution;
      if (solution != null && letters.contains(solution)) {
        cells.add([col, row]);
      }
    }
    return cells;
  }

  bool canPlaceAny({required bool player}) {
    final rack = rackFor(player: player);
    for (final pos in puzzle.letterCells) {
      if (isLocked(pos[0], pos[1]) || isPending(pos[0], pos[1])) continue;
      final solution = puzzle.cellAt(pos[0], pos[1]).solution;
      if (rack.any((t) => t.letter == solution)) return true;
    }
    return false;
  }

  void _refill(List<Tile> rack) {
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

  static void _normalizeSlots(List<Tile> rack) {
    final used = <int>{};
    for (var i = 0; i < rack.length; i++) {
      final tile = rack[i];
      if (tile.slot >= 0 && tile.slot < GameConfig.rackSize && used.add(tile.slot)) {
        continue;
      }
      rack[i] = tile.withSlot(-1);
    }
    for (var i = 0; i < rack.length; i++) {
      if (rack[i].slot < 0) rack[i] = rack[i].withSlot(_freeSlot(rack));
    }
  }

  void _endTurn() {
    if (_boardFull(puzzle, locked)) {
      finished = true;
      return;
    }
    if (consecutivePasses >= 2 &&
        bag.isEmpty &&
        !canPlaceAny(player: true) &&
        !canPlaceAny(player: false)) {
      finished = true;
      return;
    }
    playerTurn = !playerTurn;
    turnNumber++;
  }

  static int hintsFor(OpponentStrength strength) => switch (strength) {
        OpponentStrength.easy => 5,
        OpponentStrength.medium => 3,
        OpponentStrength.hard => 2,
        OpponentStrength.expert => 1,
      };

  static bool _boardFull(Puzzle puzzle, Set<String> locked) {
    for (final pos in puzzle.letterCells) {
      if (!locked.contains(cellKey(pos[0], pos[1]))) return false;
    }
    return true;
  }

  String get outcome {
    if (!finished) return 'playing';
    if (playerScore > opponentScore) return 'win';
    if (playerScore < opponentScore) return 'loss';
    return 'draw';
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'mode': mode.name,
        'seed': seed,
        'puzzle': puzzle.toJson(),
        'strength': strength.name,
        'playerRack': playerRack.map((t) => t.toJson()).toList(),
        'opponentRack': opponentRack.map((t) => t.toJson()).toList(),
        'bag': bag.map((t) => t.toJson()).toList(),
        'locked': locked.toList(),
        'pending': pending,
        'pendingTiles': _pendingTiles.values.map((t) => t.toJson()).toList(),
        'playerScore': playerScore,
        'opponentScore': opponentScore,
        'playerTurn': playerTurn,
        'hintsLeft': hintsLeft,
        'turnNumber': turnNumber,
        'finished': finished,
        'pack': pack,
        'level': level,
        'dailyKey': dailyKey,
        'consecutivePasses': consecutivePasses,
      };

  static MatchState fromJson(Map<String, Object?> json) {
    final pendingRaw = Map<String, Object?>.from(json['pending'] as Map? ?? {});
    final state = MatchState(
      id: json['id'] as String? ?? 'game',
      mode: MatchMode.values.firstWhere(
        (m) => m.name == json['mode'],
        orElse: () => MatchMode.quick,
      ),
      seed: json['seed'] as int? ?? 0,
      puzzle: Puzzle.fromJson(Map<String, Object?>.from(json['puzzle'] as Map)),
      strength: OpponentStrength.values.firstWhere(
        (s) => s.name == json['strength'],
        orElse: () => OpponentStrength.medium,
      ),
      playerRack: _tiles(json['playerRack']),
      opponentRack: _tiles(json['opponentRack']),
      bag: _tiles(json['bag']),
      locked: {...((json['locked'] as List?) ?? const []).map((e) => e.toString())},
      pending: pendingRaw.map((k, v) => MapEntry(k, v as int)),
      playerScore: json['playerScore'] as int? ?? 0,
      opponentScore: json['opponentScore'] as int? ?? 0,
      playerTurn: json['playerTurn'] as bool? ?? true,
      hintsLeft: json['hintsLeft'] as int? ?? GameConfig.startingHints,
      turnNumber: json['turnNumber'] as int? ?? 1,
      finished: json['finished'] as bool? ?? false,
      pack: json['pack'] as int?,
      level: json['level'] as int?,
      dailyKey: json['dailyKey'] as String?,
      consecutivePasses: json['consecutivePasses'] as int? ?? 0,
    );
    for (final tile in _tiles(json['pendingTiles'])) {
      state._pendingTiles[tile.id] = tile;
    }
    _normalizeSlots(state.playerRack);
    _normalizeSlots(state.opponentRack);
    return state;
  }

  static List<Tile> _tiles(Object? raw) => ((raw as List?) ?? const [])
      .map((e) => Tile.fromJson(Map<String, Object?>.from(e as Map)))
      .toList();
}
