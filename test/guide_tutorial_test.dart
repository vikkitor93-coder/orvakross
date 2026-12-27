import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orvakross/app_state.dart';
import 'package:orvakross/core/strings.dart';
import 'package:orvakross/puzzle/puzzle.dart';
import 'package:orvakross/save/profile.dart';
import 'package:orvakross/tutorial/tutorial_puzzle.dart';
import 'package:orvakross/ui/guide_screen.dart';
import 'package:orvakross/ui/shell.dart';
import 'package:orvakross/ui/tutorial_screen.dart';

class _MemoryStore extends ProfileStore {
  _MemoryStore(this.profile);

  Profile profile;

  @override
  Future<Profile> load() async => profile;

  @override
  Future<void> save(Profile profile) async {
    this.profile = profile;
  }
}

AppState _app({bool tutorialDone = true, String ui = 'is', String puzzle = 'is'}) {
  final profile = Profile.fresh()
    ..tutorialDone = tutorialDone
    ..uiLanguage = ui
    ..puzzleLanguage = puzzle;
  final store = _MemoryStore(profile);
  final app = AppState(store);
  app.profile = profile;
  app.ready = true;
  return app;
}

Future<void> _pumpShell(WidgetTester tester, AppState app, {Size size = const Size(390, 844)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(home: ShellScreen(app: app)));
  await tester.pumpAndSettle();
}

void main() {
  test('tutorial boards are valid crosswords in both languages', () {
    for (final language in ['is', 'en']) {
      final puzzle = tutorialPuzzle(language);
      expect(validatePuzzle(puzzle), isNull);
      expect(puzzle.cols, 4);
      expect(puzzle.rows, 4);
      final match = tutorialMatch(language);
      expect(match.playerRack, hasLength(5));
      expect(match.playerRack.map((t) => t.slot).toSet(), {0, 1, 2, 3, 4});
    }
  });

  test('guide and tutorial strings exist in Icelandic and English', () {
    const keys = [
      'guideHowTo',
      'guideArrowsBody',
      'guideTilesBody',
      'guideSubmitBody',
      'guideSwapBody',
      'guidePassBody',
      'guideHintBody',
      'guideScoreBody',
      'tutArrows',
      'tutDrag',
      'tutSubmit',
      'tutHint',
      'tutSwap',
      'tutPass',
      'tutScore',
    ];
    final icelandic = S(UiLanguage.isLang);
    final english = S(UiLanguage.en);
    for (final key in keys) {
      expect(icelandic(key), isNot(equals(key)));
      expect(english(key), isNot(equals(key)));
      expect(icelandic(key), isNot(equals(english(key))));
    }
  });

  testWidgets('first launch opens the tutorial and skip remembers it', (tester) async {
    final app = _app(tutorialDone: false);
    await _pumpShell(tester, app);

    expect(find.byKey(const ValueKey('tutorial-screen')), findsOneWidget);
    expect(find.text('Skoðaðu örvarnar. Ör til hægri er lárétt orð. Ör niður er lóðrétt orð.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tutorial-skip')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('tutorial-screen')), findsNothing);
    expect(app.profile.tutorialDone, isTrue);
    expect((app.store as _MemoryStore).profile.tutorialDone, isTrue);
    expect(find.text('Örvakross'), findsOneWidget);
  });

  testWidgets('Home and Settings open the guide', (tester) async {
    final app = _app();
    await _pumpShell(tester, app);

    expect(find.byKey(const ValueKey('home-guide')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('home-guide')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('guide-screen')), findsOneWidget);
    expect(find.text('Örvar'), findsOneWidget);
    expect(find.text('Stig'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('guide-topic-guideArrows')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ör til hægri'), findsOneWidget);
    await tester.tap(find.text('Til baka'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ég'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stillingar'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('settings-guide')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('settings-guide')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('guide-screen')), findsOneWidget);
  });

  testWidgets('Settings can replay the tutorial', (tester) async {
    final app = _app();
    await _pumpShell(tester, app);

    await tester.tap(find.text('Ég'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stillingar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-tutorial')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tutorial-screen')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tutorial-skip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tutorial-screen')), findsNothing);
    expect(app.profile.tutorialDone, isTrue);
  });

  testWidgets('tutorial drag, submit, hint, swap and pass on the small board', (tester) async {
    final app = _app();
    await tester.pumpWidget(MaterialApp(home: TutorialScreen(app: app)));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('tutorial-next')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tutorial-next')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Dragðu réttu flísina'), findsOneWidget);

    final matchNeeded = tutorialMatch('is').puzzle.cellAt(2, 1).solution!;
    expect(matchNeeded, 'Ó');
    final tileFinder = find.byKey(const ValueKey('tile-1'));
    final cellFinder = find.byKey(const ValueKey('cell-2-1'));
    final start = tester.getCenter(tileFinder);
    final cell = tester.getCenter(cellFinder);
    final gesture = await tester.startGesture(start);
    await gesture.moveTo(cell.translate(0, 50));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('tutorial-next')));
    await tester.pumpAndSettle();
    expect(find.textContaining('hakann'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tutorial-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Stig 1'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tutorial-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tutorial-hint')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('tutorial-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tutorial-swap')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('swap-tile-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tutorial-swap-confirm')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('tutorial-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tutorial-submit')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('tutorial-next')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Fimm flísar'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tutorial-next')));
    await tester.pumpAndSettle();
    expect(app.profile.tutorialDone, isTrue);
  });

  testWidgets('guide, tutorial and home fit on phone, tablet and PC sizes', (tester) async {
    const sizes = [
      Size(360, 640),
      Size(800, 1280),
      Size(1280, 800),
    ];
    for (final size in sizes) {
      final app = _app();
      await _pumpShell(tester, app, size: size);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('home-guide')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('home-guide')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('guide-screen')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('guide-topic-guideScore')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('fimm flísarnar'), findsOneWidget);

      await tester.pumpWidget(MaterialApp(
        key: UniqueKey(),
        home: TutorialScreen(app: app),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('tutorial-screen')), findsOneWidget);
    }
  });

  testWidgets('English guide and tutorial use English labels', (tester) async {
    final app = _app(ui: 'en', puzzle: 'en');
    await tester.pumpWidget(MaterialApp(home: GuideScreen(app: app)));
    await tester.pumpAndSettle();
    expect(find.text('How to play'), findsOneWidget);
    expect(find.text('Arrows'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(
      key: UniqueKey(),
      home: TutorialScreen(app: app),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Short tutorial'), findsOneWidget);
    expect(find.textContaining('Look at the arrows'), findsOneWidget);
  });
}
