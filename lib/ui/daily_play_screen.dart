import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../core/game_config.dart';
import '../daily/daily_run.dart';
import '../daily/daily_streak.dart';
import '../game/match.dart';
import '../game/scoring.dart';
import '../puzzle/puzzle.dart';
import '../theme/app_theme.dart';
import 'picture_clue.dart';

class DailyPlayScreen extends StatefulWidget {
  const DailyPlayScreen({super.key, required this.app, required this.run});

  final AppState app;
  final DailyRun run;

  @override
  State<DailyPlayScreen> createState() => _DailyPlayScreenState();
}

class _DailyPlayScreenState extends State<DailyPlayScreen> {
  late DailyRun run;
  final _boardKey = GlobalKey();
  final _rackKey = GlobalKey();
  final _slotKeys = List<GlobalKey>.generate(GameConfig.rackSize, (_) => GlobalKey());
  int? _dragTileId;
  Offset? _dragGlobal;
  List<List<int>> _hintCells = const [];
  String? _toast;
  Timer? _tick;

  GameColors get colors => colorsFor(widget.app.profile.theme);

  int get _now => DateTime.now().millisecondsSinceEpoch;

  @override
  void initState() {
    super.initState();
    run = widget.run;
    run.resumeClock(_now);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    run.pause(_now);
    widget.app.saveDailyRun(run);
    super.dispose();
  }

  Future<void> _persist() => widget.app.saveDailyRun(run);

  void _show(String text) {
    setState(() => _toast = text);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted && _toast == text) setState(() => _toast = null);
    });
  }

  Tile? _tile(int id) {
    for (final tile in run.rack) {
      if (tile.id == id) return tile;
    }
    return run.pendingTiles[id];
  }

  void _onDrop(Offset global) {
    final tileId = _dragTileId;
    setState(() {
      _dragTileId = null;
      _dragGlobal = null;
    });
    if (tileId == null || run.finished) return;

    final rackBox = _rackKey.currentContext?.findRenderObject() as RenderBox?;
    if (rackBox != null) {
      final local = rackBox.globalToLocal(global);
      if (local.dy >= 0 && local.dy <= rackBox.size.height) {
        for (final entry in run.pending.entries.toList()) {
          if (entry.value == tileId) {
            final parts = entry.key.split(',');
            run.returnPending(int.parse(parts[0]), int.parse(parts[1]));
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
    final tileCenter = global.translate(0, -50);
    final local = boardBox.globalToLocal(tileCenter);
    final cell = boardBox.size.width / run.puzzle.cols;
    final col = (local.dx / cell).floor();
    final row = (local.dy / cell).floor();
    if (!run.puzzle.inBounds(col, row)) return;

    String? fromKey;
    for (final entry in run.pending.entries) {
      if (entry.value == tileId) fromKey = entry.key;
    }
    if (fromKey != null) {
      final parts = fromKey.split(',');
      run.returnPending(int.parse(parts[0]), int.parse(parts[1]));
    }

    final placed = run.placeFromRack(tileId, col, row);
    if (!placed) _show(widget.app.s('wrongTile'));
    setState(() {});
    _persist();
  }

  Future<void> _submit() async {
    if (!run.submit()) return;
    if (run.finished) {
      run.markFinished(_now);
      await widget.app.completeDailyRun(run);
    } else {
      await _persist();
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.app.s;
    final c = colors;
    final elapsed = run.elapsedAt(_now);
    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: Icon(Icons.arrow_back, color: c.ink),
                      ),
                      Text(
                        '${s('dailyTime')}: ${formatDailyTime(elapsed)}',
                        style: TextStyle(color: c.ink, fontWeight: FontWeight.w700),
                      ),
                      const Spacer(),
                      if (widget.app.profile.devMode)
                        Text('${s('seed')} ${run.seed}', style: TextStyle(color: c.muted, fontSize: 12)),
                    ],
                  ),
                ),
                Expanded(child: _board(c)),
                SizedBox(
                  height: 22,
                  child: _toast == null
                      ? null
                      : Text(_toast!, textAlign: TextAlign.center, style: TextStyle(color: c.danger)),
                ),
                _rack(c),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: run.finished
                              ? null
                              : () {
                                  if (run.hintsLeft <= 0) {
                                    _show(s('noHints'));
                                    return;
                                  }
                                  final cells = run.hintCells();
                                  widget.app.profile.stats['hintsUsed'] =
                                      (widget.app.profile.stats['hintsUsed'] ?? 0) + 1;
                                  setState(() => _hintCells = cells);
                                  _show(s('hintToast'));
                                  _persist();
                                },
                          child: Text('${s('hint')} ${run.hintsLeft}'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          onPressed: run.pending.isEmpty || run.finished ? null : _submit,
                          child: const Icon(Icons.check),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_dragTileId != null && _dragGlobal != null) _dragGhost(c),
            if (run.finished) _done(s, c, elapsed),
          ],
        ),
      ),
    );
  }

  Widget _board(GameColors c) {
    final puzzle = run.puzzle;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cell = (constraints.maxWidth / puzzle.cols)
            .clamp(0, constraints.maxHeight / puzzle.rows)
            .toDouble();
        return Center(
          child: SizedBox(
            key: _boardKey,
            width: cell * puzzle.cols,
            height: cell * puzzle.rows,
            child: Column(
              children: [
                for (var r = 0; r < puzzle.rows; r++)
                  Row(
                    children: [
                      for (var col = 0; col < puzzle.cols; col++) _cell(puzzle, col, r, cell, c),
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
      final locked = run.isLocked(col, row);
      final pendingId = run.pending[cellKey(col, row)];
      final letter = run.shownLetter(col, row);
      child = Container(
        decoration: BoxDecoration(
          color: hinted ? c.hintFill : c.letterFill,
          border: Border.all(color: c.gridLine, width: 0.6),
        ),
        child: pendingId != null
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
    return SizedBox(width: size, height: size, child: child);
  }

  Widget _clue(PuzzleCell cell, double size, GameColors c) {
    final clue = cell.clues.isEmpty ? null : cell.clues.first;
    return Container(
      decoration: BoxDecoration(
        color: c.clueFill,
        border: Border.all(color: c.gridLine, width: 0.6),
      ),
      padding: const EdgeInsets.all(2),
      child: clue == null
          ? null
          : Column(
              children: [
                Align(
                  alignment: clue.dir == ArrowDir.right ? Alignment.centerRight : Alignment.bottomCenter,
                  child: Icon(
                    clue.dir == ArrowDir.right ? Icons.arrow_right : Icons.arrow_drop_down,
                    size: size * 0.28,
                    color: c.clueInk,
                  ),
                ),
                Expanded(
                  child: clue.pictureId != null
                      ? PictureClue(id: clue.pictureId!, color: c.clueInk)
                      : Text(
                          clue.text,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.clueInk,
                            fontSize: size < 34 ? 9 : (size * 0.22).clamp(10, 13),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ],
            ),
    );
  }

  Widget _rack(GameColors c) {
    return SizedBox(
      key: _rackKey,
      height: 72,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var slot = 0; slot < GameConfig.rackSize; slot++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: SizedBox(
                key: _slotKeys[slot],
                width: 52,
                height: 52,
                child: _rackSlot(slot, c),
              ),
            ),
        ],
      ),
    );
  }

  Widget _rackSlot(int slot, GameColors c) {
    Tile? tile;
    for (final item in run.rack) {
      if (item.slot == slot) tile = item;
    }
    if (tile == null) {
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: c.gridLine),
        ),
      );
    }
    final lifted = tile.id == _dragTileId;
    return GestureDetector(
      key: ValueKey('daily-tile-${tile.id}'),
      onPanStart: (d) {
        if (run.finished) return;
        setState(() {
          _dragTileId = tile!.id;
          _dragGlobal = d.globalPosition;
        });
      },
      onPanUpdate: (d) => setState(() => _dragGlobal = d.globalPosition),
      onPanEnd: (_) {
        final pos = _dragGlobal;
        if (pos != null) _onDrop(pos);
      },
      child: Opacity(opacity: lifted ? 0 : 1, child: _woodTile(tile.letter, 52, c)),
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
        style: TextStyle(color: c.tileInk, fontWeight: FontWeight.w800, fontSize: size * 0.42),
      ),
    );
  }

  Widget _dragGhost(GameColors c) {
    final tile = _dragTileId == null ? null : _tile(_dragTileId!);
    if (tile == null || _dragGlobal == null) return const SizedBox.shrink();
    final box = context.findRenderObject() as RenderBox?;
    final local = box?.globalToLocal(_dragGlobal!) ?? _dragGlobal!;
    return Positioned(
      left: local.dx - 28,
      top: local.dy - 78,
      child: IgnorePointer(child: _woodTile(tile.letter, 56, c)),
    );
  }

  Widget _done(dynamic s, GameColors c, int elapsed) {
    final best = widget.app.profile.dailyProgress.bestTimesMs[run.dateKey];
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
              Text(s('dailyDone'), style: TextStyle(color: c.ink, fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text('${s('dailyTime')}: ${formatDailyTime(elapsed)}', style: TextStyle(color: c.ink)),
              if (best != null)
                Text('${s('dailyBestTime')}: ${formatDailyTime(best)}', style: TextStyle(color: c.muted)),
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
