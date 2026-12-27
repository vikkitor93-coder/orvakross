import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:orvakross/ui/fullscreen.dart';

void main() {
  tearDown(() => debugShowFullscreenControl = null);

  test('fullscreen control is shown only when the platform allows it', () {
    debugShowFullscreenControl = null;
    expect(showFullscreenControl, isFalse);
    debugShowFullscreenControl = true;
    expect(showFullscreenControl, isTrue);
    debugShowFullscreenControl = false;
    expect(showFullscreenControl, isFalse);
  });

  testWidgets('fullscreen button is hidden unless the web control is enabled', (tester) async {
    debugShowFullscreenControl = false;
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: FullscreenButton(label: 'Allur skjárinn')),
    ));
    expect(find.byKey(const ValueKey('fullscreen-toggle')), findsNothing);
    expect(find.byType(FullscreenSettingsTile), findsNothing);

    debugShowFullscreenControl = true;
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            FullscreenButton(label: 'Allur skjárinn'),
            FullscreenSettingsTile(label: 'Allur skjárinn'),
          ],
        ),
      ),
    ));
    expect(find.byKey(const ValueKey('fullscreen-toggle')), findsOneWidget);
    expect(find.byKey(const ValueKey('fullscreen-settings')), findsOneWidget);
    expect(find.byTooltip('Allur skjárinn'), findsOneWidget);
  });
}
