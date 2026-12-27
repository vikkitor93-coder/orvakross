import '../core/game_config.dart';
import '../core/seeded_random.dart';
import '../game/match.dart';
import '../game/scoring.dart';
import '../puzzle/puzzle.dart';

class DevScene {
  const DevScene({
    required this.id,
    required this.titleKey,
    this.tab,
    this.route,
    this.matchBuilder,
    this.theme,
    this.revealSolution = false,
    this.openTutorial = false,
    this.bothThemes = false,
  });

  final String id;
  final String titleKey;
  final String? tab;
  final String? route;
  final MatchState Function(Puzzle puzzle)? matchBuilder;
  final String? theme;
  final bool revealSolution;
  final bool openTutorial;
  final bool bothThemes;
}

/// Ready states the owner can jump to. Builders do not touch the real save.
List<DevScene> devScenes() => [
      const DevScene(id: 'home', titleKey: 'devSceneHome', tab: 'home'),
      const DevScene(id: 'daily', titleKey: 'devSceneDaily', tab: 'daily'),
      const DevScene(id: 'me', titleKey: 'devSceneMe', tab: 'me'),
      const DevScene(id: 'settings', titleKey: 'devSceneSettings', route: 'settings'),
      const DevScene(id: 'backup', titleKey: 'devSceneBackup', route: 'backup'),
      const DevScene(id: 'campaign', titleKey: 'devSceneCampaign', route: 'campaign'),
      const DevScene(id: 'tutorial', titleKey: 'devSceneTutorial', openTutorial: true),
      const DevScene(id: 'awards', titleKey: 'devSceneAwards', route: 'awards'),
      const DevScene(id: 'achievements', titleKey: 'devSceneAchievements', route: 'achievements'),
      const DevScene(id: 'guide', titleKey: 'devSceneGuide', route: 'guide'),
      const DevScene(id: 'about', titleKey: 'devSceneAbout', route: 'about'),
      DevScene(id: 'quick', titleKey: 'devSceneQuick', matchBuilder: freshMatch),
      DevScene(id: 'nearEnd', titleKey: 'devSceneNearEnd', matchBuilder: nearFinishedMatch),
      DevScene(id: 'emptyRack', titleKey: 'devSceneEmptyRack', matchBuilder: emptyRackMatch),
      DevScene(id: 'opponentTurn', titleKey: 'devSceneOpponentTurn', matchBuilder: opponentTurnMatch),
      DevScene(id: 'win', titleKey: 'devSceneWin', matchBuilder: winMatch),
      DevScene(id: 'loss', titleKey: 'devSceneLoss', matchBuilder: lossMatch),
      DevScene(id: 'draw', titleKey: 'devSceneDraw', matchBuilder: drawMatch),
      DevScene(
        id: 'reveal',
        titleKey: 'devSceneReveal',
        matchBuilder: freshMatch,
        revealSolution: true,
      ),
      DevScene(id: 'noHints', titleKey: 'devSceneNoHints', matchBuilder: noHintsMatch),
      DevScene(id: 'lateCampaign', titleKey: 'devSceneLateCampaign', matchBuilder: freshMatch),
      const DevScene(id: 'themeBright', titleKey: 'devSceneThemeBright', theme: 'bright'),
      const DevScene(id: 'themeWarm', titleKey: 'devSceneThemeWarm', theme: 'warm'),
      const DevScene(id: 'bothThemes', titleKey: 'devSceneBothThemes', bothThemes: true),
    ];

MatchState freshMatch(Puzzle puzzle) {
  return MatchState.start(
    id: 'dev-${puzzle.id}',
    mode: MatchMode.quick,
    seed: puzzle.seed,
    puzzle: puzzle,
    strength: OpponentStrength.easy,
  );
}

MatchState nearFinishedMatch(Puzzle puzzle) {
  final match = freshMatch(puzzle);
  final open = match.puzzle.letterCells
      .where((p) => !match.isLocked(p[0], p[1]))
      .toList();
  final leave = open.length <= 2 ? 1 : 2;
  for (var i = 0; i < open.length - leave; i++) {
    match.locked.add(cellKey(open[i][0], open[i][1]));
  }
  redealFromBoard(match);
  return match;
}

MatchState emptyRackMatch(Puzzle puzzle) {
  final match = freshMatch(puzzle);
  match.playerRack.clear();
  match.bag.clear();
  return match;
}

MatchState opponentTurnMatch(Puzzle puzzle) {
  final match = freshMatch(puzzle);
  match.playerTurn = false;
  return match;
}

MatchState winMatch(Puzzle puzzle) {
  final match = _finishedBoard(puzzle);
  match.playerScore = 24;
  match.opponentScore = 11;
  return match;
}

MatchState lossMatch(Puzzle puzzle) {
  final match = _finishedBoard(puzzle);
  match.playerScore = 9;
  match.opponentScore = 18;
  return match;
}

MatchState drawMatch(Puzzle puzzle) {
  final match = _finishedBoard(puzzle);
  match.playerScore = 15;
  match.opponentScore = 15;
  return match;
}

MatchState noHintsMatch(Puzzle puzzle) {
  final match = freshMatch(puzzle);
  match.hintsLeft = 0;
  return match;
}

MatchState _finishedBoard(Puzzle puzzle) {
  final match = freshMatch(puzzle);
  for (final pos in match.puzzle.letterCells) {
    match.locked.add(cellKey(pos[0], pos[1]));
  }
  match.playerRack.clear();
  match.opponentRack.clear();
  match.bag.clear();
  match.finished = true;
  return match;
}

/// Rebuilds both racks and the bag from letters that are still open.
void redealFromBoard(MatchState match) {
  match.pending.clear();
  final letters = <String>[];
  for (final pos in match.puzzle.letterCells) {
    if (match.isLocked(pos[0], pos[1])) continue;
    letters.add(match.puzzle.cellAt(pos[0], pos[1]).solution!);
  }
  final rng = SeededRandom(mixSeed([match.seed, 17]));
  rng.shuffle(letters);
  var nextId = 1;
  match.bag
    ..clear()
    ..addAll([for (final letter in letters) Tile(nextId++, letter)]);
  match.playerRack.clear();
  match.opponentRack.clear();
  void draw(List<Tile> rack) {
    while (rack.length < GameConfig.rackSize && match.bag.isNotEmpty) {
      rack.add(match.bag.removeLast().withSlot(_freeSlot(rack)));
    }
  }

  draw(match.playerRack);
  draw(match.opponentRack);
}

int _freeSlot(List<Tile> rack) {
  final used = {for (final tile in rack) tile.slot};
  for (var slot = 0; slot < GameConfig.rackSize; slot++) {
    if (!used.contains(slot)) return slot;
  }
  return rack.length;
}

int emptyLetterCount(MatchState match) {
  var count = 0;
  for (final pos in match.puzzle.letterCells) {
    if (!match.isLocked(pos[0], pos[1])) count++;
  }
  return count;
}
