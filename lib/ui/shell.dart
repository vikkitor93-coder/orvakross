import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../core/error_log.dart';
import '../core/game_config.dart';
import '../game/match.dart';
import '../puzzle/generator.dart';
import '../quick/share_code.dart';
import '../save/backup.dart';
import '../save/profile.dart';
import '../theme/app_theme.dart';
import 'fullscreen.dart';
import 'game_screen.dart';
import 'share_code_panel.dart';

class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key, required this.app});

  final AppState app;

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  late String tab;
  int _versionTaps = 0;

  AppState get app => widget.app;

  @override
  void initState() {
    super.initState();
    tab = app.profile.startScreen;
    if (!app.profile.tutorialDone) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openTutorial());
    }
  }

  GameColors get colors => colorsFor(app.profile.theme);

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    final c = colors;
    final body = switch (tab) {
      'daily' => DailyTab(app: app, onPlay: _playDaily),
      'me' => MeTab(app: app, onVersionTap: _onVersionTap),
      _ => HomeTab(
          app: app,
          onQuick: _playQuick,
          onCampaign: _openCampaign,
          onDaily: () => setState(() => tab = 'daily'),
          onEnterCode: _openEnterCode,
        ),
    };
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(child: body),
      bottomNavigationBar: NavigationBar(
        backgroundColor: c.tabBar,
        selectedIndex: tab == 'daily' ? 1 : tab == 'me' ? 2 : 0,
        onDestinationSelected: (i) => setState(() {
          tab = i == 1 ? 'daily' : i == 2 ? 'me' : 'home';
        }),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined), label: s('home')),
          NavigationDestination(icon: const Icon(Icons.calendar_month_outlined), label: s('daily')),
          NavigationDestination(icon: const Icon(Icons.person_outline), label: s('me')),
        ],
      ),
    );
  }

  Future<OpponentStrength?> _pickStrength() {
    final s = app.s;
    return showDialog<OpponentStrength>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(s('chooseStrength')),
        children: [
          for (final strength in OpponentStrength.values)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, strength),
              child: Text(s(strength.name)),
            ),
        ],
      ),
    );
  }

  Future<void> _playQuick() async {
    final strength = await _pickStrength();
    if (strength == null) return;
    final match = await app.startQuick(strength);
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => GameScreen(app: app, match: match),
    ));
    setState(() {});
  }

  Future<void> _playDaily(DateTime date) async {
    final strength = await _pickStrength();
    if (strength == null) return;
    final match = await app.startDaily(date, strength);
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => GameScreen(app: app, match: match),
    ));
    setState(() {});
  }

  Future<void> _openEnterCode() async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => EnterCodeScreen(app: app),
    ));
    setState(() {});
  }

  Future<void> _openCampaign() async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => CampaignScreen(app: app),
    ));
    setState(() {});
  }

  Future<void> _openTutorial() async {
    final s = app.s;
    final steps = [s('tut1'), s('tut2'), s('tut3')];
    var i = 0;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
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
    app.profile.tutorialDone = true;
    await app.persist();
  }

  void _onVersionTap() {
    if (kReleaseMode) return;
    _versionTaps++;
    if (_versionTaps >= 7) {
      _versionTaps = 0;
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => DevScreen(app: app),
      ));
    }
  }
}

class HomeTab extends StatelessWidget {
  const HomeTab({
    super.key,
    required this.app,
    required this.onQuick,
    required this.onCampaign,
    required this.onDaily,
    required this.onEnterCode,
  });

  final AppState app;
  final VoidCallback onQuick;
  final VoidCallback onCampaign;
  final VoidCallback onDaily;
  final VoidCallback onEnterCode;

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    final c = colorsFor(app.profile.theme);
    final open = app.profile.games.where((g) => !g.finished).toList();
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: FullscreenButton(label: s('fullscreen'), color: c.ink),
          ),
          Text(s('appName'), textAlign: TextAlign.center, style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: c.ink)),
          const SizedBox(height: 8),
          Text(s('privacy'), textAlign: TextAlign.center, style: TextStyle(color: c.muted)),
          const Spacer(),
          if (open.isNotEmpty)
            FilledButton(
              onPressed: () {
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => GameScreen(app: app, match: open.last),
                ));
              },
              child: Text(s('resume')),
            ),
          const SizedBox(height: 8),
          FilledButton(onPressed: onQuick, child: Text(s('playVsComputer'))),
          const SizedBox(height: 8),
          FilledButton(onPressed: onCampaign, child: Text(s('campaign'))),
          const SizedBox(height: 8),
          FilledButton(onPressed: onDaily, child: Text(s('dailyPuzzle'))),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: onEnterCode, child: Text(s('enterCode'))),
          const SizedBox(height: 8),
          FilledButton(onPressed: null, child: Text(s('onlineSoon'))),
          const Spacer(),
          Text(
            '${s('campaignDone')}: ${app.profile.campaignLevelsDone()} / 100',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.muted),
          ),
        ],
      ),
    );
  }
}

class CampaignScreen extends StatelessWidget {
  const CampaignScreen({super.key, required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    final c = colorsFor(app.profile.theme);
    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(title: Text(s('campaign'))),
      body: ListView.builder(
        itemCount: GameConfig.campaignPacks,
        itemBuilder: (context, index) {
          final pack = index + 1;
          return ExpansionTile(
            title: Text('${s('pack')} $pack'),
            children: [
              Wrap(
                children: [
                  for (var level = 1; level <= GameConfig.levelsPerPack; level++)
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: ActionChip(
                        label: Text(app.profile.levelDone(pack, level) ? '✓ $level' : '$level'),
                        onPressed: !app.profile.levelOpen(pack, level)
                            ? null
                            : () async {
                                final match = await app.startCampaign(pack, level, OpponentStrength.medium);
                                if (!context.mounted) return;
                                await Navigator.of(context).push(MaterialPageRoute(
                                  builder: (_) => GameScreen(app: app, match: match),
                                ));
                              },
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class DailyTab extends StatefulWidget {
  const DailyTab({super.key, required this.app, required this.onPlay});
  final AppState app;
  final Future<void> Function(DateTime date) onPlay;

  @override
  State<DailyTab> createState() => _DailyTabState();
}

class _DailyTabState extends State<DailyTab> {
  late DateTime month;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    month = DateTime(now.year, now.month);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.app.s;
    final c = colorsFor(widget.app.profile.theme);
    final months = s('monthNames').split(',');
    final stars = widget.app.profile.dailyStars.values.fold(0, (a, b) => a + b);
    final first = DateTime(month.year, month.month, 1);
    final days = DateTime(month.year, month.month + 1, 0).day;
    final lead = first.weekday % 7;
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [c.dailyHeaderTop, c.dailyHeaderBottom]),
          ),
          child: Column(
            children: [
              Text(s('dailyTitle'), style: TextStyle(color: c.onPrimary, fontSize: 22, fontWeight: FontWeight.w800)),
              Text('${s('stars')}: $stars', style: TextStyle(color: c.onPrimary)),
            ],
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              onPressed: () => setState(() => month = DateTime(month.year, month.month - 1)),
              icon: const Icon(Icons.chevron_left),
            ),
            Text('${months[month.month - 1]} ${month.year}', style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
            IconButton(
              onPressed: () => setState(() => month = DateTime(month.year, month.month + 1)),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Row(
          children: [
            for (final day in s('weekdays').split(','))
              Expanded(child: Center(child: Text(day, style: TextStyle(color: c.muted, fontSize: 12)))),
          ],
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(8),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7),
            itemCount: lead + days,
            itemBuilder: (context, index) {
              if (index < lead) return const SizedBox.shrink();
              final day = index - lead + 1;
              final date = DateTime(month.year, month.month, day);
              final key = '${GameConfig.dailySeed(date)}';
              final earned = widget.app.profile.dailyStars[key];
              final future = date.isAfter(DateTime.now());
              return InkWell(
                onTap: future ? null : () => widget.onPlay(date),
                child: Container(
                  margin: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('$day', style: TextStyle(color: future ? c.muted : c.ink)),
                      if (earned != null) Text('★' * earned, style: TextStyle(color: c.primary, fontSize: 10)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: FilledButton(
            onPressed: () => widget.onPlay(DateTime.now()),
            child: Text(s('play')),
          ),
        ),
      ],
    );
  }
}

class MeTab extends StatelessWidget {
  const MeTab({super.key, required this.app, required this.onVersionTap});
  final AppState app;
  final VoidCallback onVersionTap;

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    final c = colorsFor(app.profile.theme);
    Widget row(String title, VoidCallback onTap, {String? value}) {
      return ListTile(
        title: Text(title, style: TextStyle(color: c.ink)),
        trailing: value == null ? const Icon(Icons.chevron_right) : Text(value, style: TextStyle(color: c.muted)),
        onTap: onTap,
      );
    }

    return ListView(
      children: [
        const SizedBox(height: 8),
        row(s('awards'), () => _page(context, s('awards'), _listOrEmpty(app.profile.awards, s('emptyAwards'), c))),
        row(s('achievements'), () => _page(context, s('achievements'), _listOrEmpty(app.profile.achievements, s('emptyAchievements'), c))),
        row(s('settings'), () => Navigator.push(context, MaterialPageRoute(builder: (_) => SettingsScreen(app: app)))),
        row(s('dictionaries'), () {}, value: s('dictValue')),
        row(s('backup'), () => Navigator.push(context, MaterialPageRoute(builder: (_) => BackupScreen(app: app)))),
        row(s('guide'), () => _page(context, s('guide'), Padding(padding: const EdgeInsets.all(16), child: Text(s('guideBody'))))),
        row(s('about'), () => _page(
              context,
              s('about'),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s('aboutBody')),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: onVersionTap,
                      child: Text('${s('version')} ${GameConfig.appVersion} (${GameConfig.buildNumber})'),
                    ),
                    const SizedBox(height: 12),
                    Text(s('credits')),
                    const Text('Noto Sans, SIL Open Font License 1.1.'),
                    const Text('Flutter, BSD-3-Clause.'),
                    const Text('Icelandic word list: public domain, Orðabók Háskólans.'),
                    const Text('English word list: ENABLE, public domain.'),
                    const Text('Some clues shortened from Wiktionary, CC BY-SA.'),
                  ],
                ),
              ),
            )),
      ],
    );
  }

  Widget _listOrEmpty(List<String> items, String empty, GameColors c) {
    if (items.isEmpty) {
      return Padding(padding: const EdgeInsets.all(16), child: Text(empty, style: TextStyle(color: c.muted)));
    }
    return ListView(children: [for (final item in items) ListTile(title: Text(item))]);
  }

  void _page(BuildContext context, String title, Widget body) {
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => Scaffold(appBar: AppBar(title: Text(title)), body: body),
    ));
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    return Scaffold(
      appBar: AppBar(title: Text(s('settings'))),
      body: ListView(
        children: [
          ListTile(
            title: Text(s('theme')),
            subtitle: Text(app.profile.theme == AppThemeId.warm ? s('themeB') : s('themeA')),
            onTap: () {
              app.setTheme(app.profile.theme == AppThemeId.bright ? AppThemeId.warm : AppThemeId.bright);
            },
          ),
          ListTile(
            title: Text(s('uiLanguage')),
            subtitle: Text(app.profile.uiLanguage == 'en' ? s('english') : s('icelandic')),
            onTap: () {
              app.profile.uiLanguage = app.profile.uiLanguage == 'en' ? 'is' : 'en';
              app.persist();
            },
          ),
          ListTile(
            title: Text(s('language')),
            subtitle: Text(app.profile.puzzleLanguage == 'en' ? s('english') : s('icelandic')),
            onTap: () {
              app.profile.puzzleLanguage = app.profile.puzzleLanguage == 'en' ? 'is' : 'en';
              app.persist();
            },
          ),
          ListTile(
            title: Text(s('startScreen')),
            subtitle: Text(s(app.profile.startScreen)),
            onTap: () {
              const order = ['home', 'daily', 'me'];
              final i = order.indexOf(app.profile.startScreen);
              app.profile.startScreen = order[(i + 1) % order.length];
              app.persist();
            },
          ),
          FullscreenSettingsTile(label: s('fullscreen')),
          ListTile(
            title: Text(s('resetSettings')),
            onTap: () async {
              final fresh = Profile.fresh();
              app.profile.theme = fresh.theme;
              app.profile.uiLanguage = fresh.uiLanguage;
              app.profile.puzzleLanguage = fresh.puzzleLanguage;
              app.profile.startScreen = fresh.startScreen;
              await app.persist();
            },
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(s('soundNote')),
          ),
        ],
      ),
    );
  }
}

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key, required this.app});
  final AppState app;

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  final _code = TextEditingController();
  String? _message;

  @override
  Widget build(BuildContext context) {
    final s = widget.app.s;
    return Scaffold(
      appBar: AppBar(title: Text(s('backup'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(s('privacy')),
          const SizedBox(height: 12),
          FilledButton(onPressed: _exportSave, child: Text(s('exportSave'))),
          const SizedBox(height: 8),
          FilledButton(onPressed: _exportShare, child: Text(s('exportShare'))),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _import, child: Text(s('import'))),
          const SizedBox(height: 16),
          TextField(
            controller: _code,
            decoration: InputDecoration(labelText: s('enterCode')),
          ),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _openCode, child: Text(s('openCode'))),
          if (_message != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_message!)),
        ],
      ),
    );
  }

  Uint8List _zip() => BackupCodec().encode(widget.app.profile);

  Future<void> _exportSave() async {
    final bytes = _zip();
    await FilePicker.saveFile(
      fileName: 'orvakross-backup.zip',
      bytes: bytes,
      mimeType: 'application/zip',
      dialogTitle: widget.app.s('export'),
    );
    setState(() => _message = widget.app.s('exportDone'));
  }

  Future<void> _exportShare() async {
    final bytes = _zip();
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(bytes, mimeType: 'application/zip', name: 'orvakross-backup.zip'),
        ],
        fileNameOverrides: const ['orvakross-backup.zip'],
      ),
    );
    setState(() => _message = widget.app.s('exportDone'));
  }

  Future<void> _import() async {
    final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['zip']);
    if (picked.isEmpty) return;
    final file = picked.first;
    final bytes = await file.readAsBytes();
    BackupPreview preview;
    try {
      preview = BackupCodec().decode(bytes);
    } catch (_) {
      setState(() => _message = widget.app.s('importBad'));
      return;
    }
    if (!mounted) return;
    final s = widget.app.s;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s('importPreview')),
        content: Text(
          '${s('previewSettings')}: ${preview.theme}, ${preview.uiLanguage}, ${preview.puzzleLanguage}\n'
          '${s('previewCampaign')}: ${preview.campaignLevels}\n'
          '${s('previewDaily')}: ${preview.dailyCount} (${preview.dailyStars})\n'
          '${s('previewGames')}: ${preview.gamesInProgress}\n'
          '${s('previewStats')}: ${preview.gamesPlayed}\n'
          '${s('previewAwards')}: ${preview.awards}\n'
          '${s('previewAchievements')}: ${preview.achievements}\n'
          '${preview.migrated ? s('olderSave') : ''}\n\n'
          '${s('importConfirm')}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s('no'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(s('importApply'))),
        ],
      ),
    );
    if (ok == true) {
      await widget.app.replaceProfile(preview.profile);
      setState(() => _message = s('saved'));
    }
  }

  Future<void> _openCode() async {
    final shared = ShareCode.tryParse(_code.text);
    if (shared != null) {
      final match = await widget.app.startSharedQuick(shared);
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => GameScreen(app: widget.app, match: match)));
      return;
    }
    final raw = _code.text.trim().toUpperCase();
    final parts = raw.split('-');
    try {
      if (parts.length == 3 && parts[0] == 'D') {
        final seed = int.parse(parts[2]);
        final date = DateTime(seed ~/ 10000, (seed ~/ 100) % 100, seed % 100);
        final match = await widget.app.startDaily(date, OpponentStrength.medium);
        if (!mounted) return;
        await Navigator.push(context, MaterialPageRoute(builder: (_) => GameScreen(app: widget.app, match: match)));
        return;
      }
      if (parts.length == 4 && parts[0] == 'C') {
        final match = await widget.app.startCampaign(int.parse(parts[2]), int.parse(parts[3]), OpponentStrength.medium);
        if (!mounted) return;
        await Navigator.push(context, MaterialPageRoute(builder: (_) => GameScreen(app: widget.app, match: match)));
        return;
      }
      if (parts.length == 4 && parts[0] == 'Q') {
        final seed = int.parse(parts[3]);
        final strength = parts[2] == 'H'
            ? OpponentStrength.hard
            : parts[2] == 'E'
                ? OpponentStrength.easy
                : OpponentStrength.medium;
        final puzzleLanguage = parts[1] == 'EN' ? 'en' : 'is';
        final puzzle = generateQuick(widget.app.bankFor(puzzleLanguage), seed);
        final match = MatchState.start(
          id: 'quick-code-$seed',
          mode: MatchMode.quick,
          seed: seed,
          puzzle: puzzle,
          strength: strength,
        );
        widget.app.profile.games.removeWhere((g) => g.id == match.id);
        widget.app.profile.games.add(match);
        await widget.app.persist();
        if (!mounted) return;
        await Navigator.push(context, MaterialPageRoute(builder: (_) => GameScreen(app: widget.app, match: match)));
        return;
      }
      setState(() => _message = widget.app.s('badCode'));
    } catch (_) {
      setState(() => _message = widget.app.s('badCode'));
    }
  }
}

class DevScreen extends StatelessWidget {
  const DevScreen({super.key, required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    return Scaffold(
      appBar: AppBar(title: Text(s('devTitle'))),
      body: ListView(
        children: [
          SwitchListTile(
            title: Text(s('devTitle')),
            value: app.profile.devMode,
            onChanged: kReleaseMode
                ? null
                : (v) {
                    app.profile.devMode = v;
                    app.persist();
                  },
          ),
          ListTile(
            title: const Text('Open a known share-code puzzle'),
            onTap: () async {
              app.profile.devMode = true;
              final code = ShareCode(seed: 4242, language: 'is', difficulty: 'medium');
              final match = await app.startSharedQuick(code);
              if (!context.mounted) return;
              Navigator.push(context, MaterialPageRoute(
                builder: (_) => GameScreen(app: app, match: match, revealSolution: true),
              ));
            },
          ),
          ListTile(
            title: const Text('Reveal solution in a fresh quick match'),
            onTap: () async {
              app.profile.devMode = true;
              final match = await app.startQuick(OpponentStrength.easy);
              if (!context.mounted) return;
              Navigator.push(context, MaterialPageRoute(
                builder: (_) => GameScreen(app: app, match: match, revealSolution: true),
              ));
            },
          ),
          ListTile(
            title: const Text('Error log'),
            onTap: () {
              Navigator.push(context, MaterialPageRoute(
                builder: (_) => Scaffold(
                  appBar: AppBar(title: const Text('Error log')),
                  body: ListView(
                    children: [
                      for (final entry in appErrorLog.entries)
                        ListTile(title: Text(entry.message), subtitle: Text(entry.time.toIso8601String())),
                    ],
                  ),
                ),
              ));
            },
          ),
          ListTile(
            title: const Text('Copy current save'),
            onTap: () {
              Clipboard.setData(ClipboardData(text: app.profile.encode()));
            },
          ),
        ],
      ),
    );
  }
}
