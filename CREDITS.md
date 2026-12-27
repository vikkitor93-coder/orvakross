# Credits and licences

Örvakross uses only components whose licences allow reuse. Full licence texts that are shipped with the app are in `assets/licenses/`.

The Icelandic clue database is a separate file, `assets/words/is.json.gz`, under CC BY-SA 4.0. See `assets/words/IS-CLUES-LICENSE.txt`.

## App code

The Flutter app code in this repository is the project source. Third-party packages keep their own licences.

## Flutter and Dart packages

| Component | Licence |
| --- | --- |
| Flutter SDK | BSD-3-Clause |
| material_ui | BSD-3-Clause |
| cupertino_icons | MIT |
| archive | MIT |
| file_picker | MIT |
| share_plus | BSD-3-Clause |
| shared_preferences | BSD-3-Clause |
| path_provider | BSD-3-Clause |
| web | BSD-3-Clause |

## Font

Noto Sans, copyright 2018 The Noto Project Authors. SIL Open Font License 1.1. See `assets/licenses/NotoSans-OFL.txt`.

## Icelandic words and clues

`assets/words/is.json.gz` is CC BY-SA 4.0 because it contains shortened definitions from Íslensk nútímamálsorðabók, December 2023 release. Share-alike means an adapted copy of that database must be offered under CC BY-SA 4.0, with credit and a note of changes. The game code and drawings are separate works bundled with the database.

- Íslensk nútímamálsorðabók, December 2023. Halldóra Jónsdóttir and Þórdís Úlfarsdóttir. CC BY-SA 4.0. Definitions shortened into clues.
- Frequency lists for Icelandic 23.06, Þórunn Arnardóttir and Anton Karl Ingason, CC BY 4.0.
- Vocabulary lists for Icelandic CEFR levels, CC BY 4.0.
- Íslenskt orðanet, CC BY 4.0.
- IceWordNet, Eiríkur Rögnvaldsson, CC BY 3.0.
- English-Icelandic glossary 21.09, CC BY 4.0, used only for picture-hint ids in the source dataset.

## English words and clues

`assets/words/en.json.gz` is CC BY 4.0.

- Open English WordNet 2025, CC BY 4.0. This work is based on Princeton WordNet. See `assets/licenses/OpenEnglishWordNet-and-Princeton-notice.txt`.
- Wikidata English lexemes, CC0 1.0.
- ESDB / SCOWL, Copyright 2000-2026 by Kevin Atkinson. See `assets/licenses/ESDB-SCOWL-copyright.txt`.
- Google Books Ngram Corpus version 20200217, CC BY 3.0.

## Changes made for the game

Unused source fields were removed. Function words and vague clues were excluded. The files are stored as gzip JSON.

## Picture clues

Picture clues are original simple drawings made for this app. No third-party artwork is included.

## Reference

The play style follows a public description of an arrow-crossword duel. No reference pictures or video are stored in this repository.
