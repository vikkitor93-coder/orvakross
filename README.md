# Örvakross

Örvakross is an offline arrow-crossword duel. Icelandic is the first language and English is the second. The game has no ads, no accounts, and no network use. Nothing is sent off the device.

This repository is the foundation: one Flutter codebase for Android, Linux, Windows, and a web preview.

## What is in this build

- Play against the computer at three strengths.
- Campaign of 10 packs with 10 levels each. Later packs use larger grids and longer words.
- One daily puzzle per calendar date. The seed is the date as `YYYYMMDD`.
- Home, daily calendar, and Me screens, with two themes.
- Drag tiles from the rack onto the board. Only the correct letter stays. A tile can be dragged back before the turn is submitted.
- Backup export and import on Me, under Afrit og kóðar. The zip stays on the device.
- Developer tools exist only in non-release builds. They are off until the version line in Settings, or on the About page, is tapped seven times. From there the owner can open test scenes, mark a spot with a note, capture the screen, read the error log, and run self-tests. Those files stay on the device.

## Requirements

- Flutter 3.50 or compatible, with Dart 3.14
- For the Android APK: Android SDK, JDK 17 or newer
- For the Linux build: clang, cmake, ninja, and GTK 3 development files

## Run

```bash
flutter pub get
flutter run -d linux
flutter run -d chrome
```

## Tests

```bash
flutter test
```

The tests cover generator determinism and crossing letters, every shipped campaign level, tile rules, scoring, the computer opponent, dragging a tile to a cell and back, backup export and import, migration from save version 0, the `HANDOFF.md` text, and the hidden developer tools.

## Android release signing

Every release APK must be signed with the same release keystore, and `versionCode` must increase on every new build. The keystore and its passwords are not stored in this repository.

Gradle reads the signing values from `android/key.properties` when that file exists. Otherwise it reads these environment variables:

- `ORVAKROSS_STORE_FILE`
- `ORVAKROSS_STORE_PASSWORD`
- `ORVAKROSS_KEY_ALIAS`
- `ORVAKROSS_KEY_PASSWORD`

`android/key.properties` looks like this:

```properties
storeFile=/absolute/path/to/orvakross-release.jks
storePassword=...
keyAlias=orvakross
keyPassword=...
```

`android/key.properties`, `*.jks`, and `*.keystore` are gitignored. A release build stops if the signing values are missing. It does not fall back to the debug key.

Build the APK:

```bash
flutter build apk --release --split-per-abi -P force-version-code-ignoring-abi=true
```

The arm64 phone file is `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`. The extra `-P` flag keeps `versionCode` equal to the build number. Without it, a split build adds 2000 for arm64, and a later update with a plain build number would not install over that APK.

The current app version is `0.1.2` and the current build number is `3`, from `pubspec.yaml`. The next APK must use a higher build number, for example `0.1.3+4`.

## Web fullscreen

On the web build, Home, the game screen, and Settings show **Allur skjárinn** / **Fullscreen** when the browser supports the Fullscreen API. The control is hidden on Android and desktop builds.

## Backup

On Me, open Afrit og kóðar.

- Flytja út writes one zip. The player can save it with the system file picker or send it with the share sheet.
- The zip contains `save.json` and `HANDOFF.md`.
- Flytja inn reads the zip, checks the format and version, shows a preview, and asks before replacing current progress.
- Save version 0 is migrated to version 1.

## Seeds

- Daily: the date as `YYYYMMDD`.
- Campaign: `100000 + pack * 1000 + level * 17 + pack * level`.
- Quick match: `500000 + matchCounter * 10 + strengthIndex`.

The same seed, language, grid, and word list always rebuild the same puzzle.

## Word lists

`assets/words/is.json.gz` and `assets/words/en.json.gz` can be replaced. Each entry has `word`, `clues` and `difficulty`. The Icelandic file is CC BY-SA 4.0 and stays a separate database. See `CREDITS.md` for the licences. Rebuild the compact files with `python3 tool/compact_clues.py` when the source datasets are available.

## Docs

- `ARCHITECTURE.md` describes the modules.
- `STATE.md` describes the save format.
- `CREDITS.md` lists third-party licences.
