import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../core/game_config.dart';
import '../game/match.dart';
import '../game/scoring.dart';
import '../puzzle/puzzle.dart';
import '../theme/app_theme.dart';
import 'picture_clue.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.app,
    required this.match,
    this.revealSolution = false,
  });

  final AppState app;
  final MatchState match;
  final bool revealSolution;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late MatchState match;
  final _boardKey = GlobalKey();
  int? _dragTileId;
  Offset? _dragGlobal;
  List<List<int>> _hintCells = const [];
  String? _toast;
  bool _busy = false;
  final Set<int> _swapPick = {};

  GameColors get colors => colorsFor(widget.app.profile.theme);

  @override
  void initState() {
    super.initState();
    match = widget.match;
    if (!match.playerTurn && !match.finished) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _runComputer());
    }
  }

  Future<void> _persist() => widget.app.saveMatch(match);

  void _show(String text) {
    setState(() => _toast = text);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted && _toast == text) setState(() => _toast = null);
    });
  }

  Future<void> _runComputer() async {
    if (_busy || match.finished || match.playerTurn) return;
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 350));
    playComputerTurn(match);
    await _persist();
    if (!mounted) return;
    setState(() => _busy = false);
    if (!match.playerTurn && !match.finished) {
      await _runComputer();
    }
  }

  Future<void> _afterPlayerTurn() async {
    await _persist();
    if (!match.finished && !match.playerTurn) {
      await _runComputer();
    } else if (mounted) {
      setState(() {});
    }
  }

  Tile? _tile(int id) {
    for (final tile in match.playerRack) {
      if (tile.id == id) return tile;
    }
    return null;
  }

  void _onDrop(Offset global) {
    final tileId = _dragTileId;
    setState(() {
      _dragTileId = null;
      _dragGlobal = null;
    });
    if (tileId == null || !match.playerTurn || match.finished) return;

    final rackBox = _rackKey.currentContext?.findRenderObject() as RenderBox?;
    if (rackBox != null) {
      final local = rackBox.globalToLocal(global);
      if (local.dy >= 0 && local.dy <= rackBox.size.height) {
        // Dropped on the rack: return a pending tile if this tile is pending.
        for (final entry in match.pending.entries.toList()) {
          if (entry.value == tileId) {
            final parts = entry.key.split(',');
            match.returnPending(int.parse(parts[0]), int.parse(parts[1]));
            setState(() {});
            _persist();
            return;
          }
        }
        return;
      }
    }

    final boardBox = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (boardBox == null) return;
    // The tile is drawn above the finger, so the cell under the tile is used.
    final tileCenter = global.translate(0, -50);
    final local = boardBox.globalToLocal(tileCenter);
    final cell = boardBox.size.width / match.puzzle.cols;
    final col = (local.dx / cell).floor();
    final row = (local.dy / cell).floor();
    if (!match.puzzle.inBounds(col, row)) return;

    // If this tile was already pending somewhere, pick it up first.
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
      _show(widget.app.s('wrongTile'));
    }
    setState(() {});
    _persist();
  }

  final _rackKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final s = widget.app.s;
    final c = colors;
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                _topBar(s, c),
                Expanded(child: _board(c)),
                if (_toast != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    child: Text(_toast!, textAlign: TextAlign.center, style: TextStyle(color: c.danger)),
                  ),
                _rack(c),
                _actions(s, c),
              ],
            ),
            if (_dragTileId != null && _dragGlobal != null) _dragGhost(c),
            if (match.finished) _gameOver(s, c),
          ],
        ),
      ),
    );
  }

  Widget _topBar(dynamic s, GameColors c) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: Icon(Icons.arrow_back, color: c.ink),
          ),
          _pill(s('you'), match.playerScore, match.playerTurn, c),
          const SizedBox(width: 6),
          _pill(s('opponent'), match.opponentScore, !match.playerTurn, c),
          const Spacer(),
          if (!kReleaseMode && widget.app.profile.devMode)
            Text('${s('seed')} ${match.seed}', style: TextStyle(color: c.muted, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _pill(String label, int score, bool active, GameColors c) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: active ? c.scoreActive : c.scoreIdle,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        '$label $score',
        style: TextStyle(
          color: active ? c.onPrimary : c.ink,
          fontWeight: FontWeight.w700,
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
      final letter = widget.revealSolution
          ? cell.solution
          : match.shownLetter(col, row);
      child = Container(
        decoration: BoxDecoration(
          color: hinted ? c.hintFill : c.letterFill,
          border: Border.all(color: c.gridLine, width: 0.6),
        ),
        child: pendingId != null && !widget.revealSolution
            ? _woodTile(letter ?? '', size * 0.86, c, lifted: false)
            : Center(
                child: Text(
                  letter ?? '',
                  style: TextStyle(
                    color: locked || widget.revealSolution ? c.lockedInk : c.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: size * 0.42,
                  ),
                ),
              ),
      );
      if (pendingId != null) {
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

  Widget _rack(GameColors c) {
    final tiles = match.playerRack;
    return Container(
      key: _rackKey,
      height: 72,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < GameConfig.rackSize; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: SizedBox(
                key: ValueKey('rack-slot-$i'),
                width: 52,
                height: 56,
                child: i < tiles.length
                    ? Opacity(
                        opacity: tiles[i].id == _dragTileId ? 0 : 1,
                        child: _rackTile(tiles[i], c),
                      )
                    : const SizedBox.expand(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _rackTile(Tile tile, GameColors c) {
    return GestureDetector(
      key: ValueKey('tile-${tile.id}'),
      onPanStart: (d) {
        if (!match.playerTurn || match.finished) return;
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
      child: _woodTile(tile.letter, 52, c, lifted: false),
    );
  }

  Widget _woodTile(String letter, double size, GameColors c, {required bool lifted}) {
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
        boxShadow: [
          BoxShadow(
            color: const Color(0x66000000),
            blurRadius: lifted ? 12 : 3,
            offset: Offset(0, lifted ? 6 : 2),
          ),
        ],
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
    // Keep the tile above the finger so the finger does not cover it.
    return Positioned(
      left: local.dx - 28,
      top: local.dy - 78,
      child: IgnorePointer(
        child: Transform.scale(
          scale: 1.08,
          child: _woodTile(tile.letter, 56, c, lifted: true),
        ),
      ),
    );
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

  Widget _actions(dynamic s, GameColors c) {
    final canSubmit = match.pending.isNotEmpty && match.playerTurn && !match.finished;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: match.playerTurn && !match.finished && match.pending.isEmpty
                  ? _openSwap
                  : null,
              child: Text(s('swap')),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: c.primary),
              onPressed: !match.playerTurn || match.finished
                  ? null
                  : () async {
                      if (canSubmit) {
                        match.submit();
                      } else if (match.pending.isEmpty) {
                        match.pass();
                      }
                      setState(() => _hintCells = const []);
                      await _afterPlayerTurn();
                    },
              child: canSubmit ? const Icon(Icons.check) : Text(s('pass')),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton(
              onPressed: match.playerTurn && !match.finished
                  ? () {
                      if (match.hintsLeft <= 0) {
                        _show(s('noHints'));
                        return;
                      }
                      final cells = match.hintCells();
                      widget.app.profile.stats['hintsUsed'] =
                          (widget.app.profile.stats['hintsUsed'] ?? 0) + 1;
                      setState(() => _hintCells = cells);
                      _show(s('hintToast'));
                      _persist();
                    }
                  : null,
              child: Text('${s('hint')} ${match.hintsLeft}'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openSwap() async {
    _swapPick.clear();
    final s = widget.app.s;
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
                            child: _woodTile(tile.letter, 48, c, lifted: _swapPick.contains(tile.id)),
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
                          onPressed: _swapPick.isEmpty
                              ? null
                              : () {
                                  match.swap(_swapPick.toList());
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
    if (mounted) {
      setState(() {});
      await _afterPlayerTurn();
    }
  }

  Widget _gameOver(dynamic s, GameColors c) {
    final title = switch (match.outcome) {
      'win' => s('youWin'),
      'loss' => s('youLose'),
      _ => s('draw'),
    };
    return ColoredBox(
      color: const Color(0x99000000),
      child: Center(
        child: Container(
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(s('gameOver'), style: TextStyle(color: c.muted)),
              Text(title, style: TextStyle(color: c.ink, fontSize: 24, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text('${match.playerScore} – ${match.opponentScore}', style: TextStyle(color: c.ink)),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(s('close')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
