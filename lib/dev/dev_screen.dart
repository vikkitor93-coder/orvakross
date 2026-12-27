import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../core/error_log.dart';
import '../puzzle/campaign.dart';
import '../puzzle/generator.dart';
import '../save/profile.dart';
import '../theme/app_theme.dart';
import '../ui/game_screen.dart';
import 'dev_capture.dart';
import 'dev_errors.dart';
import 'dev_gate.dart';
import 'dev_notes.dart';
import 'dev_scenes.dart';
import 'dev_self_tests.dart';
import 'dev_session.dart';

class DevScreen extends StatefulWidget {
  const DevScreen({super.key, required this.app});

  final AppState app;

  @override
  State<DevScreen> createState() => _DevScreenState();
}

class _DevScreenState extends State<DevScreen> {
  AppState get app => widget.app;

  @override
  void initState() {
    super.initState();
    DevSession.showScreen('dev');
    appDevNotes.load();
    appDevCaptures.load();
  }

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    return Scaffold(
      key: const ValueKey('dev-screen'),
      appBar: AppBar(title: Text(s('devTitle'))),
      body: ListView(
        children: [
          SwitchListTile(
            key: const ValueKey('dev-mode-switch'),
            title: Text(s('devTitle')),
            subtitle: Text(s('devPrivacy')),
            value: app.profile.devMode,
            onChanged: !devToolsAvailable
                ? null
                : (v) {
                    app.profile.devMode = v;
                    app.persist();
                    setState(() {});
                  },
          ),
          ListTile(
            title: Text(s('devScenes')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => DevScenesScreen(app: app)),
            ),
          ),
          ListTile(
            title: Text(s('devNotes')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => DevNotesScreen(app: app)),
            ),
          ),
          ListTile(
            title: Text(s('devCaptures')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => DevCapturesScreen(app: app)),
            ),
          ),
          ListTile(
            key: const ValueKey('dev-capture-now'),
            title: Text(s('devCapture')),
            onTap: () async {
              await appDevCaptures.captureNow(profile: app.profile);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(s('devCaptureSaved'))),
              );
            },
          ),
          ListTile(
            title: Text(s('devErrors')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => DevErrorScreen(app: app)),
            ),
          ),
          ListTile(
            key: const ValueKey('dev-self-tests'),
            title: Text(s('devSelfTests')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => DevSelfTestScreen(app: app)),
            ),
          ),
          ListTile(
            title: Text(s('devReveal')),
            onTap: () async {
              app.profile.devMode = true;
              await app.persist();
              final puzzle = generateQuick(
                app.bankFor(app.profile.puzzleLanguage),
                4242,
              );
              final match = freshMatch(puzzle);
              if (!context.mounted) return;
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => GameScreen(
                    app: app,
                    match: match,
                    revealSolution: true,
                    sandbox: true,
                  ),
                ),
              );
            },
          ),
          ListTile(
            title: Text(s('devCopySave')),
            onTap: () {
              Clipboard.setData(ClipboardData(text: app.profile.encode()));
            },
          ),
          ListTile(
            title: Text(s('devThrowError')),
            onTap: () {
              appErrorLog.add(
                StateError('developer test error'),
                StackTrace.current,
              );
            },
          ),
        ],
      ),
    );
  }
}

class DevScenesScreen extends StatelessWidget {
  const DevScenesScreen({super.key, required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    return Scaffold(
      appBar: AppBar(title: Text(s('devScenes'))),
      body: ListView(
        children: [
          for (final scene in devScenes())
            ListTile(
              key: ValueKey('dev-scene-${scene.id}'),
              title: Text(s(scene.titleKey)),
              onTap: () => openDevScene(context, app, scene),
            ),
        ],
      ),
    );
  }
}

Future<void> openDevScene(BuildContext context, AppState app, DevScene scene) async {
  if (scene.theme == 'bright') {
    app.setTheme(AppThemeId.bright);
  } else if (scene.theme == 'warm') {
    app.setTheme(AppThemeId.warm);
  }
  if (scene.bothThemes) {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DevThemesScreen(app: app)),
    );
    return;
  }
  if (scene.openTutorial) {
    final open = DevSession.openTutorial;
    if (open != null) {
      await open();
    } else {
      await showDevTutorial(context, app);
    }
    return;
  }
  if (scene.tab != null) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    DevSession.requestTab(scene.tab!);
    DevSession.showScreen(scene.tab!);
    return;
  }
  if (scene.route != null) {
    final open = DevSession.openRoute;
    if (open != null) {
      await open(scene.route!);
      return;
    }
    await _plainPage(context, scene.route!, scene.route!);
    return;
  }
  if (scene.matchBuilder != null) {
    final late = scene.id == 'lateCampaign';
    final puzzle = late
        ? generateCampaign(app.bankFor(app.profile.puzzleLanguage), 10, 10)
        : generateQuick(app.bankFor(app.profile.puzzleLanguage), 4242);
    final match = scene.matchBuilder!(puzzle);
    DevSession.showScreen(
      'game',
      seed: match.seed,
      matchId: match.id,
      matchJson: match.toJson(),
    );
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GameScreen(
          app: app,
          match: match,
          revealSolution: scene.revealSolution,
          sandbox: true,
        ),
      ),
    );
  }
}

Future<void> _plainPage(BuildContext context, String title, String body) {
  return Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Padding(padding: const EdgeInsets.all(16), child: Text(body)),
      ),
    ),
  );
}

Future<void> showDevTutorial(BuildContext context, AppState app) async {
  final s = app.s;
  final steps = [s('tut1'), s('tut2'), s('tut3')];
  var i = 0;
  await showDialog<void>(
    context: context,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setDialog) {
          return AlertDialog(
            title: Text(s('tutorial')),
            content: Text(steps[i]),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(s('skip')),
              ),
              FilledButton(
                onPressed: () {
                  if (i >= steps.length - 1) {
                    Navigator.pop(context);
                  } else {
                    setDialog(() => i++);
                  }
                },
                child: Text(i >= steps.length - 1 ? s('done') : s('next')),
              ),
            ],
          );
        },
      );
    },
  );
}

class DevThemesScreen extends StatelessWidget {
  const DevThemesScreen({super.key, required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(app.s('devSceneBothThemes'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _themeCard(app.s('themeA'), brightColors),
          const SizedBox(height: 12),
          _themeCard(app.s('themeB'), warmColors),
        ],
      ),
    );
  }

  Widget _themeCard(String title, GameColors c) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.gridLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(color: c.ink, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Container(height: 28, color: c.primary),
          const SizedBox(height: 8),
          Container(height: 28, color: c.clueFill),
          const SizedBox(height: 8),
          Container(
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [c.tileTop, c.tileBottom]),
            ),
            child: Text('A', style: TextStyle(color: c.tileInk, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}

class DevNotesScreen extends StatefulWidget {
  const DevNotesScreen({super.key, required this.app});

  final AppState app;

  @override
  State<DevNotesScreen> createState() => _DevNotesScreenState();
}

class _DevNotesScreenState extends State<DevNotesScreen> {
  @override
  void initState() {
    super.initState();
    appDevNotes.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.app.s;
    return Scaffold(
      appBar: AppBar(title: Text(s('devNotes'))),
      body: appDevNotes.notes.isEmpty
          ? Center(child: Text(s('devEmptyNotes')))
          : ListView(
              children: [
                for (final note in appDevNotes.notes.reversed)
                  ListTile(
                    title: Text(note.text),
                    subtitle: Text(
                      '${note.time.toIso8601String()} · ${note.screen}'
                      '${note.seed == null ? '' : ' · ${s('seed')} ${note.seed}'}'
                      ' · ${note.x.toStringAsFixed(0)},${note.y.toStringAsFixed(0)}',
                    ),
                  ),
                ListTile(
                  title: Text(s('devClear')),
                  onTap: () async {
                    await appDevNotes.clear();
                    if (mounted) setState(() {});
                  },
                ),
              ],
            ),
    );
  }
}

class DevCapturesScreen extends StatefulWidget {
  const DevCapturesScreen({super.key, required this.app});

  final AppState app;

  @override
  State<DevCapturesScreen> createState() => _DevCapturesScreenState();
}

class _DevCapturesScreenState extends State<DevCapturesScreen> {
  @override
  void initState() {
    super.initState();
    appDevCaptures.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.app.s;
    return Scaffold(
      appBar: AppBar(title: Text(s('devCaptures'))),
      body: appDevCaptures.captures.isEmpty
          ? Center(child: Text(s('devEmptyCaptures')))
          : ListView(
              children: [
                for (final capture in appDevCaptures.captures.reversed)
                  ListTile(
                    title: Text(capture.screen),
                    subtitle: Text(
                      '${capture.time.toIso8601String()}'
                      '${capture.seed == null ? '' : ' · ${s('seed')} ${capture.seed}'}',
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => DevCaptureDetail(app: widget.app, capture: capture),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class DevCaptureDetail extends StatelessWidget {
  const DevCaptureDetail({super.key, required this.app, required this.capture});

  final AppState app;
  final DevCapture capture;

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    return Scaffold(
      appBar: AppBar(title: Text(s('devCaptures'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FutureBuilder<Uint8List?>(
            future: capture.pictureFile == null
                ? Future.value(null)
                : appDevCaptures.store.readBytes(capture.pictureFile!),
            builder: (context, snap) {
              final bytes = snap.data;
              if (bytes == null) return Text(s('devNoPicture'));
              return Image.memory(bytes);
            },
          ),
          const SizedBox(height: 12),
          Text('${s('seed')}: ${capture.seed ?? '-'}'),
          Text(capture.state.toString()),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () async {
              final raw = capture.state['profile'];
              if (raw is! Map) return;
              final ok = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text(s('devLoadCapture')),
                  content: Text(s('devLoadConfirm')),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(s('no')),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(s('yes')),
                    ),
                  ],
                ),
              );
              if (ok == true) {
                await app.replaceProfile(
                  Profile.fromJson(Map<String, Object?>.from(raw)),
                );
              }
            },
            child: Text(s('devLoadCapture')),
          ),
        ],
      ),
    );
  }
}

class DevErrorScreen extends StatefulWidget {
  const DevErrorScreen({super.key, required this.app});

  final AppState app;

  @override
  State<DevErrorScreen> createState() => _DevErrorScreenState();
}

class _DevErrorScreenState extends State<DevErrorScreen> {
  @override
  void initState() {
    super.initState();
    appErrorLog.addListener(_refresh);
  }

  @override
  void dispose() {
    appErrorLog.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.app.s;
    return Scaffold(
      appBar: AppBar(title: Text(s('devErrors'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton(
                    key: const ValueKey('dev-export-errors'),
                    onPressed: () async {
                      await FilePicker.saveFile(
                        fileName: 'orvakross-errors.txt',
                        bytes: appDevErrors.exportBytes(),
                        mimeType: 'text/plain',
                        dialogTitle: s('devExport'),
                      );
                    },
                    child: Text(s('devExport')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      await appDevErrors.clear();
                    },
                    child: Text(s('devClear')),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: appErrorLog.entries.isEmpty
                ? Center(child: Text(s('devEmptyErrors')))
                : ListView(
                    children: [
                      for (final entry in appErrorLog.entries.reversed)
                        ListTile(
                          title: Text(entry.message),
                          subtitle: Text(
                            '${entry.time.toIso8601String()}\n${entry.stack ?? ''}',
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class DevSelfTestScreen extends StatefulWidget {
  const DevSelfTestScreen({super.key, required this.app});

  final AppState app;

  @override
  State<DevSelfTestScreen> createState() => _DevSelfTestScreenState();
}

class _DevSelfTestScreenState extends State<DevSelfTestScreen> {
  List<SelfTestResult>? _results;
  bool _running = false;

  Future<void> _run() async {
    setState(() {
      _running = true;
      _results = null;
    });
    List<SelfTestResult> results;
    try {
      results = await DevSelfTests(
        icelandic: widget.app.icelandic,
        english: widget.app.english,
      ).run();
    } catch (e) {
      results = [SelfTestResult('self-tests', false, e.toString())];
    }
    if (!mounted) return;
    setState(() {
      _running = false;
      _results = results;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.app.s;
    final results = _results;
    final passed = results?.where((r) => r.passed).length ?? 0;
    return Scaffold(
      key: const ValueKey('dev-self-test-screen'),
      appBar: AppBar(title: Text(s('devSelfTests'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: FilledButton(
              key: const ValueKey('dev-run-self-tests'),
              onPressed: _running ? null : _run,
              child: Text(_running ? s('devTestsRunning') : s('devRunTests')),
            ),
          ),
          if (results != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '${s('devTestsDone')}: $passed / ${results.length}',
                key: const ValueKey('dev-self-test-summary'),
              ),
            ),
          Expanded(
            child: results == null
                ? const SizedBox.shrink()
                : ListView(
                    children: [
                      for (final result in results)
                        ListTile(
                          leading: Icon(
                            result.passed ? Icons.check : Icons.close,
                            color: result.passed ? Colors.green : Colors.red,
                          ),
                          title: Text(result.name),
                          subtitle: result.detail == null ? null : Text(result.detail!),
                          trailing: Text(result.passed ? s('devPass') : s('devFail')),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
