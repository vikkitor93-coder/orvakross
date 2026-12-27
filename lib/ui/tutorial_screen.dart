import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../core/game_config.dart';
import '../game/match.dart';
import '../game/scoring.dart';
import '../puzzle/puzzle.dart';
import '../theme/app_theme.dart';
import '../tutorial/tutorial_puzzle.dart';
import 'picture_clue.dart';

enum TutorialStep { arrows, drag, submit, hint, swap, pass, score }

/// Short skippable lesson on a small fixed board.
class TutorialScreen extends StatefulWidget {
  const TutorialScreen({super.key, required this.app});

  final AppState app;

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> {
  late MatchState match;
  TutorialStep step = TutorialStep.arrows;
  final _boardKey = GlobalKey();
  final _rackKey = GlobalKey();
  final _slotKeys = List<GlobalKey>.generate(GameConfig.rackSize, (_) => GlobalKey());
  int? _dragTileId;
  Offset? _dragGlobal;
  List<List<int>> _hintCells = const [];
  String? _toast;
  final Set<int> _swapPick = {};
  bool _closing = false;
  bool _allowPop = false;
  bool _didHint = false;
  bool _didSwap = false;
  bool _didPass = false;

  AppState get app => widget.app;
  GameColors get colors => colorsFor(app.profile.theme);

  @override
  void initState() {
    super.initState();
    match = tutorialMatch(app.profile.puzzleLanguage);
  }

  bool get _actionDone {
    switch (step) {
      case TutorialStep.arrows:
      case TutorialStep.score:
        return true;
      case TutorialStep.drag:
        return match.pending.isNotEmpty;
      case TutorialStep.submit:
        return match.playerScore > 0 && match.pending.isEmpty;
      case TutorialStep.hint:
        return _didHint;
      case TutorialStep.swap:
        return _didSwap;
      case TutorialStep.pass:
        return _didPass;
    }
  }

  String get _instructionKey {
    switch (step) {
      case TutorialStep.arrows:
        return 'tutArrows';
      case TutorialStep.drag:
        return 'tutDrag';
      case TutorialStep.submit:
        return 'tutSubmit';
      case TutorialStep.hint:
        return 'tutHint';
      case TutorialStep.swap:
        return 'tutSwap';
      case TutorialStep.pass:
        return 'tutPass';
      case TutorialStep.score:
        return 'tutScore';
    }
  }

  void _show(String text) {
    setState(() => _toast = text);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted && _toast == text) setState(() => _toast = null);
    });
  }

  Future<void> _finish() async {
    if (_closing) return;
    _closing = true;
    app.profile.tutorialDone = true;
    await app.persist();
    if (!mounted) return;
    setState(() => _allowPop = true);
    Navigator.of(context).pop();
  }

  void _next() {
    if (!_actionDone) {
      _show(app.s('tutNeedAction'));
      return;
    }
    if (step == TutorialStep.score) {
      _finish();
      return;
    }
    setState(() {
      step = TutorialStep.values[step.index + 1];
      _hintCells = const [];
    });
  }

  void _keepPlayerTurn() {
    match.playerTurn = true;
    match.finished = false;
  }

  Tile? _tile(int id) {
    for (final tile in match.playerRack) {
      if (tile.id == id) return tile;
    }
    return null;
  }

  Tile? _pendingTile(int id) {
    for (final entry in match.pending.entries) {
      if (entry.value == id) {
        final parts = entry.key.split(',');
        final letter = match.puzzle.cellAt(int.parse(parts[0]), int.parse(parts[1])).solution ?? '';
        return Tile(id, letter);
      }
    }
    return null;
  }

  bool get _canDrag =>
      step == TutorialStep.drag || step == TutorialStep.submit;

  void _onDrop(Offset global) {
    final tileId = _dragTileId;
    setState(() {
      _dragTileId = null;
      _dragGlobal = null;
    });
    if (tileId == null || !_canDrag) return;

    final rackBox = _rackKey.currentContext?.findRenderObject() as RenderBox?;
    if (rackBox != null) {
      final local = rackBox.globalToLocal(global);
      if (local.dy >= 0 && local.dy <= rackBox.size.height) {
        for (final entry in match.pending.entries.toList()) {
          if (entry.value == tileId) {
            final parts = entry.key.split(',');
            match.returnPending(int.parse(parts[0]), int.parse(parts[1]));
            setState(() {});
            return;
          }
        }
        return;
      }
    }

    final boardBox = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (boardBox == null) return;
    final tileCenter = global.translate(0, -50);
    final local = boardBox.globalToLocal(tileCenter);
    final cell = boardBox.size.width / match.puzzle.cols;
    final col = (local.dx / cell).floor();
    final row = (local.dy / cell).floor();
    if (!match.puzzle.inBounds(col, row)) return;

    String? fromKey;
    for (final entry in match.pending.entries) {
      if (entry.value == tileId) fromKey = entry.key;
    }
    if (fromKey != null) {
      final parts = fromKey.split(',');
      match.returnPending(int.parse(parts[0]), int.parse(parts[1]));
    }

    final placed = match.placeFromRack(tileId, col, row);
    if (!placed) {
      _show(app.s('wrongTile'));
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = app.s;
    final c = colors;
    final stepNumber = step.index + 1;
    final total = TutorialStep.values.length;
    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish();
      },
      child: Scaffold(
        key: const ValueKey('tutorial-screen'),
        backgroundColor: c.background,
        body: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                    child: Row(
                      children: [
                        TextButton(
                          key: const ValueKey('tutorial-skip'),
                          onPressed: _finish,
                          child: Text(s('skip')),
                        ),
                        Expanded(
                          child: Text(
                            s('tutorial'),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: c.ink, fontWeight: FontWeight.w800, fontSize: 18),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Text(
                            '$stepNumber / $total',
                            style: TextStyle(color: c.muted, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    child: Text(
                      s(_instructionKey),
                      key: const ValueKey('tutorial-instruction'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.ink, fontSize: 15, height: 1.25),
                    ),
                  ),
                  Text(
                    '${s('score')} ${match.playerScore}',
                    style: TextStyle(color: c.ink, fontWeight: FontWeight.w700),
                  ),
                  Expanded(child: _board(c)),
                  SizedBox(
                    height: 20,
                    child: _toast == null
                        ? null
                        : Text(_toast!, textAlign: TextAlign.center, style: TextStyle(color: c.danger)),
                  ),
                  _rack(c),
                  _actions(s, c),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        key: const ValueKey('tutorial-next'),
                        onPressed: _actionDone ? _next : null,
                        child: Text(step == TutorialStep.score ? s('done') : s('next')),
                      ),
                    ),
                  ),
                ],
              ),
              if (_dragTileId != null && _dragGlobal != null) _dragGhost(c),
            ],
          ),
        ),
      ),
    );
  }

  Widget _board(GameColors c) {
    final puzzle = match.puzzle;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cell = (constraints.maxWidth / puzzle.cols)
            .clamp(0, constraints.maxHeight / puzzle.rows)
            .toDouble();
        final width = cell * puzzle.cols;
        final height = cell * puzzle.rows;
        return Center(
          child: SizedBox(
            key: _boardKey,
            width: width,
            height: height,
            child: Column(
              children: [
                for (var r = 0; r < puzzle.rows; r++)
                  Row(
                    children: [
                      for (var col = 0; col < puzzle.cols; col++)
                        _cell(puzzle, col, r, cell, c),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _cell(Puzzle puzzle, int col, int row, double size, GameColors c) {
    final cell = puzzle.cellAt(col, row);
    final hinted = _hintCells.any((p) => p[0] == col && p[1] == row);
    Widget child;
    if (cell.kind == CellKind.block) {
      child = ColoredBox(color: c.background);
    } else if (cell.kind == CellKind.clue) {
      child = _clue(cell, size, c);
    } else {
      final locked = match.isLocked(col, row);
      final pendingId = match.pending[cellKey(col, row)];
      final draggingAway = pendingId != null && pendingId == _dragTileId;
      final letter = draggingAway ? '' : match.shownLetter(col, row);
      child = Container(
        decoration: BoxDecoration(
          color: hinted ? c.hintFill : c.letterFill,
          border: Border.all(color: c.gridLine, width: 0.6),
        ),
        child: pendingId != null && !draggingAway
            ? _woodTile(letter ?? '', size * 0.86, c)
            : Center(
                child: Text(
                  letter ?? '',
                  style: TextStyle(
                    color: locked ? c.lockedInk : c.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: size * 0.42,
                  ),
                ),
              ),
      );
      if (pendingId != null && _canDrag) {
        child = GestureDetector(
          onPanStart: (d) => setState(() {
            _dragTileId = pendingId;
            _dragGlobal = d.globalPosition;
          }),
          onPanUpdate: (d) => setState(() => _dragGlobal = d.globalPosition),
          onPanEnd: (_) {
            final pos = _dragGlobal;
            if (pos != null) _onDrop(pos);
          },
          child: child,
        );
      }
    }
    return SizedBox(
      key: ValueKey('cell-$col-$row'),
      width: size,
      height: size,
      child: child,
    );
  }

  Widget _clue(PuzzleCell cell, double size, GameColors c) {
    final clues = cell.clues;
    return Container(
      decoration: BoxDecoration(
        color: c.clueFill,
        border: Border.all(color: c.gridLine, width: 0.6),
      ),
      padding: const EdgeInsets.all(1),
      child: Column(
        children: [
          for (final clue in clues.take(2))
            Expanded(
              child: Row(
                children: [
                  Icon(
                    clue.dir == ArrowDir.right ? Icons.arrow_right : Icons.arrow_drop_down,
                    size: size * 0.28,
                    color: c.clueInk,
                  ),
                  Expanded(
                    child: clue.pictureId != null
                        ? PictureClue(id: clue.pictureId!, color: c.clueInk)
                        : Text(
                            clue.text,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: c.clueInk, fontSize: size * 0.16, height: 1.05),
                          ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Tile? _tileInSlot(int slot) {
    for (final tile in match.playerRack) {
      if (tile.slot == slot) return tile;
    }
    return null;
  }

  Widget _rack(GameColors c) {
    return Container(
      key: _rackKey,
      height: 64,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < GameConfig.rackSize; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: SizedBox(
                key: _slotKeys[i],
                width: 48,
                height: 52,
                child: _rackSlot(i, c),
              ),
            ),
        ],
      ),
    );
  }

  Widget _rackSlot(int slot, GameColors c) {
    final tile = _tileInSlot(slot);
    final lifted = tile != null && tile.id == _dragTileId;
    return Stack(
      key: ValueKey('rack-slot-$slot'),
      alignment: Alignment.center,
      children: [
        if (lifted)
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.muted.withValues(alpha: 0.45),
            ),
          ),
        if (tile != null)
          Opacity(
            opacity: lifted ? 0 : 1,
            child: _rackTile(tile, c),
          ),
      ],
    );
  }

  Widget _rackTile(Tile tile, GameColors c) {
    return GestureDetector(
      key: ValueKey('tile-${tile.id}'),
      onPanStart: (d) {
        if (!_canDrag) return;
        setState(() {
          _dragTileId = tile.id;
          _dragGlobal = d.globalPosition;
        });
      },
      onPanUpdate: (d) => setState(() => _dragGlobal = d.globalPosition),
      onPanEnd: (_) {
        final pos = _dragGlobal;
        if (pos != null) _onDrop(pos);
      },
      child: _woodTile(tile.letter, 48, c),
    );
  }

  Widget _woodTile(String letter, double size, GameColors c) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c.tileTop, c.tileBottom],
        ),
        border: Border.all(color: c.tileEdge),
      ),
      child: Text(
        letter,
        style: TextStyle(
          color: c.tileInk,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.42,
        ),
      ),
    );
  }

  Widget _dragGhost(GameColors c) {
    final tile = _dragTileId == null ? null : (_tile(_dragTileId!) ?? _pendingTile(_dragTileId!));
    if (tile == null || _dragGlobal == null) return const SizedBox.shrink();
    final box = context.findRenderObject() as RenderBox?;
    final local = box?.globalToLocal(_dragGlobal!) ?? _dragGlobal!;
    return Positioned(
      left: local.dx - 26,
      top: local.dy - 74,
      child: IgnorePointer(
        child: _woodTile(tile.letter, 52, c),
      ),
    );
  }

  Widget _actions(dynamic s, GameColors c) {
    final canSubmit = match.pending.isNotEmpty;
    final swapOn = step == TutorialStep.swap && match.pending.isEmpty;
    final passOn = step == TutorialStep.pass && match.pending.isEmpty;
    final hintOn = step == TutorialStep.hint;
    final submitOn = step == TutorialStep.submit && canSubmit;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              key: const ValueKey('tutorial-swap'),
              onPressed: swapOn ? _openSwap : null,
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(s('swap'))),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton(
              key: const ValueKey('tutorial-submit'),
              style: FilledButton.styleFrom(backgroundColor: c.primary),
              onPressed: submitOn
                  ? () {
                      match.submit();
                      _keepPlayerTurn();
                      setState(() => _hintCells = const []);
                    }
                  : passOn
                      ? () {
                          match.pass();
                          _keepPlayerTurn();
                          setState(() => _didPass = true);
                        }
                      : null,
              child: canSubmit && step == TutorialStep.submit
                  ? const Icon(Icons.check)
                  : FittedBox(fit: BoxFit.scaleDown, child: Text(s('pass'))),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton(
              key: const ValueKey('tutorial-hint'),
              onPressed: hintOn
                  ? () {
                      if (match.hintsLeft <= 0) {
                        _show(s('noHints'));
                        return;
                      }
                      final cells = match.hintCells();
                      setState(() {
                        _hintCells = cells;
                        _didHint = true;
                      });
                      _show(s('hintToast'));
                    }
                  : null,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('${s('hint')} ${match.hintsLeft}'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openSwap() async {
    _swapPick.clear();
    final s = app.s;
    final c = colors;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheet) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(s('swapTiles'), style: TextStyle(color: c.ink, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(s('swapHelp'), style: TextStyle(color: c.muted)),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final tile in match.playerRack)
                        GestureDetector(
                          key: ValueKey('swap-tile-${tile.id}'),
                          onTap: () {
                            setSheet(() {
                              if (_swapPick.contains(tile.id)) {
                                _swapPick.remove(tile.id);
                              } else if (_swapPick.length < 5) {
                                _swapPick.add(tile.id);
                              }
                            });
                          },
                          child: Opacity(
                            opacity: _swapPick.contains(tile.id) ? 1 : 0.55,
                            child: _woodTile(tile.letter, 48, c),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(s('cancel')),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          key: const ValueKey('tutorial-swap-confirm'),
                          onPressed: _swapPick.isEmpty
                              ? null
                              : () {
                                  match.swap(_swapPick.toList());
                                  _keepPlayerTurn();
                                  _didSwap = true;
                                  Navigator.pop(context);
                                },
                          child: Text(s('swapAndPass')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    if (mounted) setState(() {});
  }
}

Future<void> openTutorial(BuildContext context, AppState app) {
  return Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => TutorialScreen(app: app),
  ));
}
