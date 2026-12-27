import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orvakross/app_state.dart';
import 'package:orvakross/core/error_log.dart';
import 'package:orvakross/core/strings.dart';
import 'package:orvakross/dev/dev_capture.dart';
import 'package:orvakross/dev/dev_errors.dart';
import 'package:orvakross/dev/dev_export.dart';
import 'package:orvakross/dev/dev_gate.dart';
import 'package:orvakross/dev/dev_host.dart';
import 'package:orvakross/dev/dev_notes.dart';
import 'package:orvakross/dev/dev_scenes.dart';
import 'package:orvakross/dev/dev_screen.dart';
import 'package:orvakross/dev/dev_self_tests.dart';
import 'package:orvakross/dev/dev_store.dart';
import 'package:orvakross/save/backup.dart';
import 'package:orvakross/save/profile.dart';
import 'package:orvakross/ui/shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    temp = await Directory.systemTemp.createTemp('orvakross-dev-');
    DevStore.instance = DevStore(rootOverride: temp);
    appDevNotes.notes.clear();
    appDevCaptures.captures.clear();
    appErrorLog.clear();
  });

  tearDown(() async {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
    DevStore.instance = DevStore();
  });

  test('seven version taps unlock developer mode', () {
    final unlock = DevUnlock();
    for (var i = 0; i < 6; i++) {
      expect(unlock.tap(), isFalse);
    }
    expect(unlock.tap(), isTrue);
    expect(unlock.tap(), isFalse);
  });

  test('near-finished and empty-rack scenes have the expected shape', () {
    final near = nearFinishedMatch(tinySelfTestPuzzle());
    expect(emptyLetterCount(near), inInclusiveRange(1, 2));
    expect(near.playerRack, isNotEmpty);

    final empty = emptyRackMatch(tinySelfTestPuzzle());
    expect(empty.playerRack, isEmpty);
    expect(empty.bag, isEmpty);
  });

  test('notes save locally and travel in the backup zip', () async {
    final notes = DevNotes(store: DevStore.instance);
    await notes.add(
      text: 'cell looks wrong',
      x: 20,
      y: 40,
      width: 200,
      height: 400,
      picture: null,
    );
    final again = DevNotes(store: DevStore.instance);
    await again.load();
    expect(again.notes.single.text, 'cell looks wrong');
    expect(again.notes.single.x, 20);

    final extras = await DevExport(store: DevStore.instance, notes: again).extras();
    final zip = BackupCodec().encode(Profile.fresh(), extras: extras);
    expect(DevExport.fileNames(zip), contains('dev/notes.json'));
    expect(BackupCodec().decode(zip).profile.uiLanguage, 'is');
  });

  test('captures keep the seed and profile on disk', () async {
    final captures = DevCaptures(store: DevStore.instance);
    final profile = Profile.fresh()..matchCounter = 3;
    final capture = await captures.captureNow(profile: profile);
    expect(capture.state['profile'], isA<Map>());
    final again = DevCaptures(store: DevStore.instance);
    await again.load();
    expect(again.captures, isNotEmpty);
    expect(again.captures.last.state['profile'], isA<Map>());
  });

  test('error log export stays local text', () async {
    final log = ErrorLog();
    log.add('disk full', StackTrace.current);
    final errors = DevErrors(store: DevStore.instance, log: log);
    await errors.persist();
    final text = errors.exportText();
    expect(text, contains('disk full'));
    expect(text, contains('Nothing in this file was sent anywhere.'));
    final loaded = ErrorLog();
    final again = DevErrors(store: DevStore.instance, log: loaded);
    await again.load();
    expect(loaded.entries.single.message, 'disk full');
  });

  test('self-tests pass without touching a live profile', () async {
    final results = await DevSelfTests(store: DevStore.instance).run();
    final failed = results.where((r) => !r.passed).toList();
    expect(failed, isEmpty, reason: failed.map((r) => '${r.name}: ${r.detail}').join('\n'));
    expect(results, isNotEmpty);
  });

  test('developer strings exist in Icelandic and English', () {
    const keys = [
      'devScenes',
      'devNotes',
      'devMark',
      'devCapture',
      'devErrors',
      'devSelfTests',
      'devPrivacy',
    ];
    for (final key in keys) {
      expect(S(UiLanguage.isLang)(key), isNot(key));
      expect(S(UiLanguage.en)(key), isNot(key));
    }
  });

  testWidgets('six taps on the settings version do nothing, seven open the tools', (tester) async {
    final store = _MemoryStore();
    final app = AppState(store);
    app.profile = store.profile;
    app.ready = true;

    await tester.pumpWidget(MaterialApp(
      home: ShellScreen(app: app),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text(app.s('me')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(app.s('settings')));
    await tester.pumpAndSettle();

    final version = find.byKey(const ValueKey('settings-version'));
    expect(version, findsOneWidget);
    for (var i = 0; i < 6; i++) {
      await tester.tap(version);
      await tester.pump();
    }
    expect(find.byKey(const ValueKey('dev-screen')), findsNothing);

    await tester.tap(version);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dev-screen')), findsOneWidget);
    expect(find.text(app.s('devScenes')), findsOneWidget);
    expect(find.text(app.s('devNotes')), findsOneWidget);
    expect(find.text(app.s('devErrors')), findsOneWidget);
    expect(find.text(app.s('devSelfTests')), findsOneWidget);
  });

  testWidgets('developer switch shows the mark and capture keys', (tester) async {
    final store = _MemoryStore();
    final app = AppState(store);
    app.profile = store.profile..devMode = true;
    app.ready = true;

    await tester.pumpWidget(MaterialApp(
      home: DevHost(
        app: app,
        child: ShellScreen(app: app),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('dev-overlay-mark')), findsOneWidget);
    expect(find.byKey(const ValueKey('dev-overlay-capture')), findsOneWidget);
  });

  testWidgets('self-test screen reports pass and fail counts', (tester) async {
    final store = _MemoryStore();
    final app = AppState(store);
    app.profile = store.profile;
    app.ready = true;

    await tester.pumpWidget(MaterialApp(
      home: DevSelfTestScreen(app: app),
    ));
    await tester.tap(find.byKey(const ValueKey('dev-run-self-tests')));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 3));
    });
    await tester.pump();

    expect(find.byKey(const ValueKey('dev-self-test-summary')), findsOneWidget);
    expect(find.text(app.s('devFail')), findsNothing);
    expect(find.text(app.s('devPass')), findsWidgets);
  });
}
