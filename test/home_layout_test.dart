import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orvakross/app_state.dart';
import 'package:orvakross/save/profile.dart';
import 'package:orvakross/ui/shell.dart';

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
  testWidgets('home fits on a small phone without scrolling', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = _MemoryStore();
    final app = AppState(store);
    app.profile = store.profile;
    app.ready = true;

    await tester.pumpWidget(MaterialApp(home: ShellScreen(app: app)));
    await tester.pump();

    expect(find.text('Spila gegn tölvu'), findsOneWidget);
    expect(find.text('Sláðu inn kóða'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.byType(Scrollable), findsNothing);
  });
}
