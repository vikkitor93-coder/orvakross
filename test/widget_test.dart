import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orvakross/app_state.dart';
import 'package:orvakross/core/game_config.dart';
import 'package:orvakross/game/match.dart';
import 'package:orvakross/save/profile.dart';
import 'package:orvakross/ui/game_screen.dart';

import 'game_test.dart';

class _MemoryStore extends ProfileStore {
  Profile profile = Profile.fresh()..tutorialDone = true;

  @override
  Future<Profile> load() async => profile;

  @override
  Future<void> save(Profile profile) async {
    this.profile = profile;
  }
}

void main() {
  testWidgets('dragging a tile onto a cell and back returns it to the rack', (tester) async {
    final store = _MemoryStore();
    final app = AppState(store);
    app.profile = store.profile;
    app.ready = true;
    final match = MatchState.start(
      id: 'drag',
      mode: MatchMode.quick,
      seed: 3,
      puzzle: tinyPuzzle(),
      strength: OpponentStrength.easy,
    );
    // Give the rack a letter that fits the first empty cell.
    final target = match.puzzle.letterCells.firstWhere((p) => !match.isLocked(p[0], p[1]));
    final needed = match.puzzle.cellAt(target[0], target[1]).solution!;
    final tile = match.playerRack.firstWhere(
      (t) => t.letter == needed,
      orElse: () => match.playerRack.first,
    );
    // If the dealt rack lacks that letter, the test still checks a legal drag
    // only when the letter is present. Force the needed letter onto the rack.
    if (tile.letter != needed) {
      match.playerRack[0] = Tile(tile.id, needed, tile.slot);
    }
    final dragTile = match.playerRack.firstWhere((t) => t.letter == needed);

    await tester.pumpWidget(MaterialApp(
      home: GameScreen(app: app, match: match),
    ));
    await tester.pumpAndSettle();

    final tileFinder = find.byKey(ValueKey('tile-${dragTile.id}'));
    final cellFinder = find.byKey(ValueKey('cell-${target[0]}-${target[1]}'));
    expect(tileFinder, findsOneWidget);
    expect(cellFinder, findsOneWidget);

    final start = tester.getCenter(tileFinder);
    final cell = tester.getCenter(cellFinder);
    // The drop uses a point above the finger, matching the lifted tile.
    final fingerOnCell = cell.translate(0, 50);
    final gesture = await tester.startGesture(start);
    await gesture.moveTo(fingerOnCell);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(match.pending, isNotEmpty);

    final pendingCell = tester.getCenter(cellFinder);
    final back = await tester.startGesture(pendingCell);
    final rack = tester.getCenter(find.byKey(const ValueKey('rack-slot-0')));
    await back.moveTo(rack);
    await tester.pump();
    await back.up();
    await tester.pumpAndSettle();

    expect(match.pending, isEmpty);
    expect(match.playerRack.any((t) => t.id == dragTile.id), isTrue);
  });

  testWidgets('a wrong letter leaves the cell and returns to its rack slot', (tester) async {
    final store = _MemoryStore();
    final app = AppState(store);
    app.profile = store.profile;
    app.ready = true;
    final match = MatchState.start(
      id: 'reject',
      mode: MatchMode.quick,
      seed: 3,
      puzzle: tinyPuzzle(),
      strength: OpponentStrength.easy,
    );
    final target = match.puzzle.letterCells.firstWhere((p) => !match.isLocked(p[0], p[1]));
    final needed = match.puzzle.cellAt(target[0], target[1]).solution!;
    final wrong = match.playerRack.firstWhere(
      (t) => t.letter != needed,
      orElse: () => match.playerRack.first,
    );
    if (wrong.letter == needed) {
      match.playerRack[0] = Tile(wrong.id, needed == 'A' ? 'B' : 'A', wrong.slot);
    }
    final dragTile = match.playerRack.firstWhere((t) => t.letter != needed);
    final slot = dragTile.slot;

    await tester.pumpWidget(MaterialApp(
      home: GameScreen(app: app, match: match),
    ));
    await tester.pumpAndSettle();

    final tileFinder = find.byKey(ValueKey('tile-${dragTile.id}'));
    final cellFinder = find.byKey(ValueKey('cell-${target[0]}-${target[1]}'));
    final start = tester.getCenter(tileFinder);
    final cell = tester.getCenter(cellFinder);
    final gesture = await tester.startGesture(start);
    await gesture.moveTo(cell.translate(0, 50));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(match.pending, isEmpty);
    expect(match.playerRack.any((t) => t.id == dragTile.id && t.slot == slot), isTrue);
    expect(find.byKey(ValueKey('tile-${dragTile.id}')), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });
}
