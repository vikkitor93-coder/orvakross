import 'package:flutter/widgets.dart';

/// Live session facts used by notes, captures and test scenes.
/// Nothing here is sent off the device.
class DevSession {
  DevSession._();

  static final GlobalKey captureKey = GlobalKey(debugLabel: 'dev-capture');
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>(debugLabel: 'dev-nav');

  static final ValueNotifier<String?> tabRequest = ValueNotifier<String?>(null);

  /// Shell registers these so test scenes can open existing screens
  /// without the developer folder importing the shell.
  static Future<void> Function(String route)? openRoute;
  static Future<void> Function()? openTutorial;

  static String screen = 'app';
  static int? seed;
  static String? matchId;
  static Map<String, Object?>? matchJson;

  static void showScreen(String name, {int? seed, String? matchId, Map<String, Object?>? matchJson}) {
    screen = name;
    DevSession.seed = seed;
    DevSession.matchId = matchId;
    DevSession.matchJson = matchJson;
  }

  static void requestTab(String tab) {
    tabRequest.value = tab;
  }

  static Map<String, Object?> snapshot() => {
        'screen': screen,
        'seed': seed,
        'matchId': matchId,
        'match': matchJson,
      };
}
