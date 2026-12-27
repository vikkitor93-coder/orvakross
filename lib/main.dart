import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'dev/dev_capture.dart';
import 'dev/dev_errors.dart';
import 'dev/dev_host.dart';
import 'dev/dev_notes.dart';
import 'dev/dev_session.dart';
import 'save/profile.dart';
import 'theme/app_theme.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await appDevErrors.install();
  await appDevNotes.load();
  await appDevCaptures.load();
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
          navigatorKey: DevSession.navigatorKey,
          title: app.s('appName'),
          debugShowCheckedModeBanner: false,
          theme: materialTheme(colors),
          builder: (context, child) => DevHost(
            app: app,
            child: child ?? const SizedBox.shrink(),
          ),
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
