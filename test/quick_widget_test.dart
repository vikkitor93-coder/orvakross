import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orvakross/app_state.dart';
import 'package:orvakross/core/game_config.dart';
import 'package:orvakross/quick/ai_turn.dart';
import 'package:orvakross/quick/quick_match.dart';
import 'package:orvakross/quick/test_puzzle_source.dart';
import 'package:orvakross/save/profile.dart';
import 'package:orvakross/ui/game_screen.dart';
import 'package:orvakross/ui/share_code_panel.dart';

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
  testWidgets('quick match shows a share code and waits for the player', (tester) async {
    final store = _MemoryStore();
    final app = AppState(store, puzzles: const TestPuzzleSource());
    app.profile = store.profile;
    app.ready = true;
    final match = startQuickMatch(
      source: app.puzzles!,
      id: 'widget-quick',
      seed: 4242,
      language: 'is',
      strength: OpponentStrength.medium,
    );

    await tester.pumpWidget(MaterialApp(
      home: GameScreen(app: app, match: match),
    ));
    await tester.pump();

    expect(find.byKey(const ValueKey('share-code-text')), findsOneWidget);
    expect(find.text(codeForMatch(match).encode()), findsOneWidget);
    expect(match.playerTurn, isTrue);
    expect(match.pending, isEmpty);
    expect(find.byKey(const ValueKey('opponent-thinking')), findsNothing);

    await tester.tap(find.text('Pass'));
    await tester.pump();
    expect(find.byKey(const ValueKey('opponent-thinking')), findsOneWidget);
    expect(match.playerTurn, isFalse);

    await tester.pump(computerThinkDelay);
    await tester.pump();
    expect(find.byKey(const ValueKey('opponent-thinking')), findsNothing);
    expect(match.playerTurn || match.finished, isTrue);
  });

  testWidgets('entering a share code is offered as its own screen', (tester) async {
    final store = _MemoryStore();
    final app = AppState(store, puzzles: const TestPuzzleSource());
    app.profile = store.profile;
    app.ready = true;

    await tester.pumpWidget(MaterialApp(
      home: EnterCodeScreen(app: app),
    ));
    expect(find.text('Sláðu inn kóða'), findsWidgets);
    await tester.enterText(find.byType(TextField), 'IS-M-1-00');
    await tester.tap(find.text('Opna kóða'));
    await tester.pump();
    expect(find.text('Kóðinn þekkist ekki'), findsOneWidget);
  });
}
