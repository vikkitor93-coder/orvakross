import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../core/game_config.dart';
import '../puzzle/classic_generator.dart';
import '../puzzle/difficulty.dart';
import '../puzzle/puzzle.dart';
import '../theme/app_theme.dart';
import 'game_screen.dart';

class NewGameScreen extends StatefulWidget {
  const NewGameScreen({super.key, required this.app});

  final AppState app;

  @override
  State<NewGameScreen> createState() => _NewGameScreenState();
}

class _NewGameScreenState extends State<NewGameScreen> {
  int cols = 9;
  int rows = 9;
  int seed = 500010;
  PlayDifficulty difficulty = PlayDifficulty.medium;
  Puzzle? preview;
  String? error;
  bool busy = false;
  final _seed = TextEditingController(text: '500010');

  @override
  void initState() {
    super.initState();
    _rebuild();
  }

  @override
  void dispose() {
    _seed.dispose();
    super.dispose();
  }

  Future<void> _rebuild() async {
    final parsed = int.tryParse(_seed.text.trim());
    if (parsed == null || parsed < 0) {
      setState(() => error = widget.app.s('badSeed'));
      return;
    }
    seed = parsed;
    setState(() {
      busy = true;
      error = null;
    });
    final bank = widget.app.bankFor(widget.app.profile.puzzleLanguage);
    try {
      await Future<void>.delayed(Duration.zero);
      final puzzle = ClassicCrosswordGenerator(bank).generate(
        seed: seed,
        cols: cols,
        rows: rows,
        difficulty: difficulty,
      );
      if (!mounted) return;
      setState(() {
        preview = puzzle;
        busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        busy = false;
        error = '$e';
      });
    }
  }

  Future<void> _start() async {
    await _rebuild();
    if (preview == null || !mounted) return;
    final match = await widget.app.startQuick(
      OpponentStrength.values.firstWhere((s) => s.name == difficulty.id),
      layout: '${cols}x$rows',
      seed: seed,
    );
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => GameScreen(app: widget.app, match: match),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.app.s;
    final c = colorsFor(widget.app.profile.theme);
    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(title: Text(s('newGame'))),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Row(
            children: [
              Expanded(child: _stepper(s('boardWidth'), cols, (v) => cols = v)),
              const SizedBox(width: 8),
              Expanded(child: _stepper(s('boardHeight'), rows, (v) => rows = v)),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            children: [
              for (final level in PlayDifficulty.values)
                ChoiceChip(
                  label: Text(s(level.id)),
                  selected: difficulty == level,
                  onSelected: (_) {
                    setState(() => difficulty = level);
                    _rebuild();
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _seed,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: s('seedLabel')),
            onSubmitted: (_) => _rebuild(),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: busy
                      ? null
                      : () {
                          final next = DateTime.now().millisecondsSinceEpoch % 100000000;
                          _seed.text = '$next';
                          _rebuild();
                        },
                  child: Text(s('randomize')),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: busy ? null : _rebuild,
                  child: Text(s('preview')),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (busy) Text(s('generating'), textAlign: TextAlign.center),
          if (error != null) Text(error!, style: TextStyle(color: c.danger)),
          if (preview != null) _Preview(puzzle: preview!, colors: c),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: busy ? null : _start,
            child: Text(s('startGame')),
          ),
        ],
      ),
    );
  }

  Widget _stepper(String label, int value, void Function(int) assign) {
    return Row(
      children: [
        IconButton(
          onPressed: value <= minBoardSide
              ? null
              : () {
                  setState(() => assign(value - 1));
                  _rebuild();
                },
          icon: const Icon(Icons.remove),
        ),
        Expanded(child: Text('$label $value', textAlign: TextAlign.center)),
        IconButton(
          onPressed: value >= maxBoardSide
              ? null
              : () {
                  setState(() => assign(value + 1));
                  _rebuild();
                },
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({required this.puzzle, required this.colors});

  final Puzzle puzzle;
  final GameColors colors;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: puzzle.cols / puzzle.rows,
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: puzzle.cols,
        ),
        itemCount: puzzle.cols * puzzle.rows,
        itemBuilder: (context, index) {
          final cell = puzzle.cells[index];
          final clue = cell.kind == CellKind.clue;
          return Container(
            decoration: BoxDecoration(
              color: clue ? colors.clueFill : colors.letterFill,
              border: Border.all(color: colors.gridLine, width: 0.4),
            ),
            child: clue && cell.clues.isNotEmpty
                ? Icon(
                    cell.clues.first.dir == ArrowDir.down ||
                            cell.clues.first.dir == ArrowDir.rightDown
                        ? Icons.arrow_downward
                        : Icons.arrow_forward,
                    size: 10,
                    color: colors.clueInk,
                  )
                : null,
          );
        },
      ),
    );
  }
}
