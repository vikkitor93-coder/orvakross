import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../core/game_config.dart';
import 'bank_puzzle_source.dart';
import 'clue_filter.dart';
import 'difficulty.dart';
import 'layout.dart';
import 'puzzle.dart';
import 'word_bank.dart';

/// One campaign level. The seed is stable, so the same pack and level
/// always rebuild the same board for a language.
class CampaignLevel {
  const CampaignLevel({
    required this.pack,
    required this.level,
    required this.seed,
    required this.language,
  });

  final int pack;
  final int level;
  final int seed;
  final String language;

  String get id => 'campaign-$language-$pack-$level';
}

/// 10 packs x 10 levels for one language. Seeds match [GameConfig.campaignSeed].
List<CampaignLevel> campaignCatalog(String language) {
  final levels = <CampaignLevel>[];
  for (var pack = 1; pack <= GameConfig.campaignPacks; pack++) {
    for (var level = 1; level <= GameConfig.levelsPerPack; level++) {
      levels.add(CampaignLevel(
        pack: pack,
        level: level,
        seed: GameConfig.campaignSeed(pack, level),
        language: language,
      ));
    }
  }
  return levels;
}

Puzzle generateCampaign(WordBank bank, int pack, int level) =>
    generateCampaignLevel(bank, pack, level);

Puzzle generateCampaignLevel(WordBank bank, int pack, int level) {
  final spec = packSpec(pack);
  return generateLaidOut(
    bank: bank,
    seed: GameConfig.campaignSeed(pack, level),
    layout: parseLayout(spec.layout),
    difficulty: parseDifficulty(spec.difficulty),
    id: 'campaign-$pack-$level',
  );
}

/// Loads the shipped campaign boards for one language.
Map<String, Puzzle> parseCampaignBoards(Uint8List bytes) {
  final decoded = bytes.length >= 2 && bytes[0] == 0x1f && bytes[1] == 0x8b
      ? Uint8List.fromList(GZipDecoder().decodeBytes(bytes))
      : bytes;
  final json = jsonDecode(utf8.decode(decoded)) as Map<String, dynamic>;
  final levels = (json['levels'] as List).cast<dynamic>();
  final boards = <String, Puzzle>{};
  for (final item in levels) {
    final map = Map<String, Object?>.from(item as Map);
    final pack = map['pack'] as int;
    final level = map['level'] as int;
    boards['$pack-$level'] = Puzzle.fromJson(
      Map<String, Object?>.from(map['puzzle'] as Map),
    );
  }
  return boards;
}

Puzzle campaignBoard(Map<String, Puzzle> boards, int pack, int level) {
  final puzzle = boards['$pack-$level'];
  if (puzzle == null) {
    throw StateError('Campaign board $pack-$level is missing');
  }
  return puzzle;
}

/// A level is valid when the board matches the puzzle rules.
/// It is solvable when every letter cell has a solution letter that belongs
/// to its across and down words, every slot has a usable clue, and the
/// unrevealed letters can all be placed from the solution.
String? campaignLevelProblem(Puzzle puzzle, WordBank bank) {
  final invalid = validatePuzzle(puzzle);
  if (invalid != null) return invalid;
  if (puzzle.words.isEmpty) return 'no words';
  if (puzzle.language != bank.language) return 'language mismatch';

  for (final word in puzzle.words) {
    if (word.clue.trim().isEmpty) return 'empty clue for ${word.answer}';
    if (isFunctionWord(word.answer, puzzle.language)) {
      return 'function word ${word.answer}';
    }
    if (isVagueClue(word.clue, puzzle.language, word.answer)) {
      return 'vague clue for ${word.answer}';
    }
    final entry = bank.lookup(word.answer);
    if (entry == null) return 'answer ${word.answer} missing from bank';
    if (word.answer.length != word.cells.length) {
      return 'length mismatch ${word.answer}';
    }
  }

  for (final pos in puzzle.letterCells) {
    final cell = puzzle.cellAt(pos[0], pos[1]);
    final letter = cell.solution;
    if (letter == null || letter.isEmpty) return 'empty letter cell';
    final owners = puzzle.words.where(
      (w) => w.cells.any((c) => c[0] == pos[0] && c[1] == pos[1]),
    );
    if (owners.isEmpty) {
      return 'letter ${pos[0]},${pos[1]} belongs to no word';
    }
    for (final word in owners) {
      final index =
          word.cells.indexWhere((c) => c[0] == pos[0] && c[1] == pos[1]);
      if (word.answer[index] != letter) {
        return 'crossing mismatch at ${pos[0]},${pos[1]}';
      }
    }
  }

  for (final starter in puzzle.starters) {
    if (!puzzle.inBounds(starter[0], starter[1])) return 'starter out of bounds';
    if (puzzle.cellAt(starter[0], starter[1]).kind != CellKind.letter) {
      return 'starter is not a letter';
    }
  }

  // Every remaining letter is known from the solution, so a player who
  // places the matching tiles can finish the board.
  final remaining = puzzle.letterCells
      .where(
        (pos) => !puzzle.starters.any((s) => s[0] == pos[0] && s[1] == pos[1]),
      )
      .length;
  if (remaining <= 0) return 'no letters left to place';
  return null;
}

bool campaignLevelIsSolvable(Puzzle puzzle, WordBank bank) =>
    campaignLevelProblem(puzzle, bank) == null;
