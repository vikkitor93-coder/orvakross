# Architecture

Örvakross is one Flutter app. Game rules do not depend on widgets, so later work can change the screens without rewriting the rules.

## Layout

| Path | Role |
| --- | --- |
| `lib/core/game_config.dart` | Scoring, rack size, campaign size, seed formulas, app version |
| `lib/core/strings.dart` | Every user-facing string, Icelandic and English |
| `lib/core/seeded_random.dart` | The only random source |
| `lib/core/error_log.dart` | In-memory error log |
| `lib/theme/app_theme.dart` | Both themes and every colour |
| `lib/puzzle/` | Puzzle JSON, word banks, seeded generator |
| `lib/game/` | Match state, scoring, computer opponent |
| `lib/save/` | Profile, backup zip, handoff text, save migration |
| `lib/ui/` | Screens, board, drag, picture clues |
| `lib/dev/` | Hidden developer tools: scenes, notes, captures, error log, self-tests |
| `assets/words/` | Compact gzip word and clue banks |
| `assets/campaign/` | Campaign catalog: 10 packs x 10 levels, rebuilt from seeds |
| `lib/puzzle/campaign.dart` | Campaign catalog, level checks |
| `lib/puzzle/clue_filter.dart` | Function-word and vague-clue filters |
| `lib/ui/credits_screen.dart` | Credits and licences |
| `assets/fonts/` | Noto Sans |

## Puzzle generation

`PuzzleGenerator` builds a Scandinavian block grid from a seed. A clue border surrounds letter runs. The run length is 3 on early boards and 4 on later campaign packs. The filler places words so every letter matches both its across word and its down word. The same seed and word bank always produce the same board.

Daily puzzles use the date seed. Campaign puzzles use the campaign seed. Quick matches use the quick-match seed. The seed formulas are in `GameConfig`. The 100 campaign levels per language are generated from those seeds and shipped as boards in `assets/campaign/`. Function words and vague clues are excluded before a board is filled. Packs 1-4 stay on tiers 1-3.

## Match

A match deals tiles from the unrevealed solution letters. A tile is accepted only when its letter equals the cell solution. Placed tiles stay on the board until the player submits, returns them, or the turn ends. The computer uses the same placement rules. Its choices come from the match seed and the turn number.

## Save and backup

The profile is stored locally with `shared_preferences`. Export writes a zip with `save.json` and `HANDOFF.md`. Import validates the zip, migrates older versions, shows a preview, and replaces progress only after confirmation.

## Release and developer builds

`kReleaseMode` hides the developer screen and forces developer mode off. Debug and profile builds can open it by tapping the version line seven times in Settings, or on the About page. Developer notes, captures and the error log stay on the device. A debug backup zip may include a `dev/` folder. Import still reads `save.json` and ignores unknown files.
