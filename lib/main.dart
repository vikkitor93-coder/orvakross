import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'core/error_log.dart';
import 'save/profile.dart';
import 'theme/app_theme.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    appErrorLog.add(details.exception, details.stack);
  };
  final app = AppState(ProfileStore());
  await app.load();
  runApp(OrvakrossApp(app: app));
}

class OrvakrossApp extends StatelessWidget {
  const OrvakrossApp({super.key, required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: app,
      builder: (context, _) {
        final colors = colorsFor(app.profile.theme);
        return MaterialApp(
          title: app.s('appName'),
          debugShowCheckedModeBanner: false,
          theme: materialTheme(colors),
          home: !app.ready
              ? Scaffold(
                  body: Center(
                    child: Text(app.loadError ?? app.s('loading')),
                  ),
                )
              : ShellScreen(app: app),
        );
      },
    );
  }
}
