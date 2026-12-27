import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../game/match.dart';
import '../quick/quick_match.dart';
import '../quick/share_code.dart';
import '../theme/app_theme.dart';
import 'game_screen.dart';

Future<void> copyAndShareCode(String code) async {
  await Clipboard.setData(ClipboardData(text: code));
  // Desktop and some browsers turn a text share into a mail draft.
  // Copying is enough there. Android and iOS get the system share sheet.
  final mobile = !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  if (!mobile) return;
  await SharePlus.instance.share(ShareParams(text: code));
}

class EnterCodeScreen extends StatefulWidget {
  const EnterCodeScreen({super.key, required this.app});

  final AppState app;

  @override
  State<EnterCodeScreen> createState() => _EnterCodeScreenState();
}

class _EnterCodeScreenState extends State<EnterCodeScreen> {
  final _code = TextEditingController();
  String? _message;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.app.s;
    final c = colorsFor(widget.app.profile.theme);
    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(title: Text(s('enterCode'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(s('shareCodeHelp'), style: TextStyle(color: c.muted)),
          const SizedBox(height: 12),
          TextField(
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(labelText: s('enterCode')),
            onSubmitted: (_) => _open(),
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: _open, child: Text(s('openCode'))),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_message!, style: TextStyle(color: c.danger)),
            ),
        ],
      ),
    );
  }

  Future<void> _open() async {
    final parsed = ShareCode.tryParse(_code.text);
    if (parsed == null) {
      setState(() => _message = widget.app.s('badCode'));
      return;
    }
    final match = await widget.app.startSharedQuick(parsed);
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => GameScreen(app: widget.app, match: match),
    ));
  }
}

class MatchShareBar extends StatelessWidget {
  const MatchShareBar({
    super.key,
    required this.app,
    required this.match,
  });

  final AppState app;
  final MatchState match;

  @override
  Widget build(BuildContext context) {
    if (match.mode != MatchMode.quick) return const SizedBox.shrink();
    final s = app.s;
    final c = colorsFor(app.profile.theme);
    final code = codeForMatch(match).encode();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              code,
              key: const ValueKey('share-code-text'),
              style: TextStyle(
                color: c.ink,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
          ),
          TextButton(
            key: const ValueKey('copy-share-code'),
            onPressed: () async {
              await copyAndShareCode(code);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(s('codeCopied'))),
              );
            },
            child: Text(s('shareCode')),
          ),
        ],
      ),
    );
  }
}
