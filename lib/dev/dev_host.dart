import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../core/error_log.dart';
import '../theme/app_theme.dart';
import 'dev_capture.dart';
import 'dev_gate.dart';
import 'dev_notes.dart';
import 'dev_screen.dart';
import 'dev_session.dart';

/// Wraps the app so captures, marks and error banners can sit above every screen.
class DevHost extends StatefulWidget {
  const DevHost({super.key, required this.app, required this.child});

  final AppState app;
  final Widget child;

  @override
  State<DevHost> createState() => _DevHostState();
}

class _DevHostState extends State<DevHost> {
  bool _marking = false;
  bool _overlayReady = false;
  String? _banner;
  String? _toast;
  int _seenErrors = 0;

  AppState get app => widget.app;

  bool get _active => devToolsAvailable && app.profile.devMode && app.ready;

  @override
  void initState() {
    super.initState();
    _seenErrors = appErrorLog.entries.length;
    appErrorLog.addListener(_onError);
    app.addListener(_onApp);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _overlayReady = true);
    });
  }

  @override
  void dispose() {
    appErrorLog.removeListener(_onError);
    app.removeListener(_onApp);
    super.dispose();
  }

  void _onApp() {
    if (mounted) setState(() {});
  }

  void _onError() {
    if (!_active) {
      _seenErrors = appErrorLog.entries.length;
      return;
    }
    if (appErrorLog.entries.length > _seenErrors && mounted) {
      _seenErrors = appErrorLog.entries.length;
      setState(() => _banner = appErrorLog.entries.last.message);
    }
  }

  Future<void> _capture() async {
    await appDevCaptures.captureNow(profile: app.profile);
    _showToast(app.s('devCaptureSaved'));
  }

  void _showToast(String text) {
    if (!mounted) return;
    setState(() => _toast = text);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted && _toast == text) setState(() => _toast = null);
    });
  }

  Future<void> _onMarkTap(TapDownDetails details, Size size) async {
    setState(() => _marking = false);
    final picture = await appDevCaptures.grabPng();
    if (!mounted) return;
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(app.s('devNoteTitle')),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 4,
          decoration: InputDecoration(hintText: app.s('devNoteHint')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(app.s('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: Text(app.s('devSaveNote')),
          ),
        ],
      ),
    );
    if (text == null || text.isEmpty) return;
    await appDevNotes.add(
      text: text,
      x: details.localPosition.dx,
      y: details.localPosition.dy,
      width: size.width,
      height: size.height,
      picture: picture,
      extra: {'profileTheme': app.profile.theme.name},
    );
    _showToast(app.s('devNoteSaved'));
  }

  @override
  Widget build(BuildContext context) {
    final colors = colorsFor(app.profile.theme);
    Widget body = widget.child;
    if (_active && _marking) {
      body = LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) => _onMarkTap(details, size),
            child: Stack(
              children: [
                widget.child,
                Positioned(
                  left: 12,
                  right: 12,
                  top: 12,
                  child: Material(
                    color: colors.surface,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        app.s('devTapSpot'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: colors.ink),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    }

    return RepaintBoundary(
      key: DevSession.captureKey,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(child: body),
          if (_active && _overlayReady)
            Positioned(
              right: 8,
              top: 48,
              child: ExcludeFocus(
                child: Row(
                  children: [
                    _chip(
                      key: const ValueKey('dev-overlay-mark'),
                      label: app.s('devMark'),
                      color: colors,
                      onTap: () => setState(() => _marking = true),
                    ),
                    const SizedBox(width: 6),
                    _chip(
                      key: const ValueKey('dev-overlay-capture'),
                      label: app.s('devCapture'),
                      color: colors,
                      onTap: _capture,
                    ),
                  ],
                ),
              ),
            ),
          if (_toast != null)
            Positioned(
              left: 12,
              right: 12,
              bottom: 80,
              child: Material(
                color: colors.surface,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(_toast!, textAlign: TextAlign.center, style: TextStyle(color: colors.ink)),
                ),
              ),
            ),
          if (_active && _banner != null)
            Positioned(
              left: 8,
              right: 8,
              top: 84,
              child: Material(
                color: colors.danger,
                child: ListTile(
                  title: Text(
                    '${app.s('devErrorBanner')}: $_banner',
                    style: TextStyle(color: colors.onPrimary),
                  ),
                  trailing: IconButton(
                    icon: Icon(Icons.close, color: colors.onPrimary),
                    onPressed: () => setState(() => _banner = null),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _chip({
    required Key key,
    required String label,
    required GameColors color,
    required VoidCallback onTap,
  }) {
    return Material(
      key: key,
      color: color.primary,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(label, style: TextStyle(color: color.onPrimary, fontSize: 12)),
        ),
      ),
    );
  }
}

/// Opens the developer screen after the unlock sequence.
Future<void> openDevScreen(BuildContext context, AppState app) async {
  if (!devToolsAvailable) return;
  final nav = DevSession.navigatorKey.currentState ?? Navigator.of(context);
  await nav.push(
    MaterialPageRoute<void>(
      builder: (_) => DevScreen(app: app),
      settings: const RouteSettings(name: 'dev'),
    ),
  );
}
