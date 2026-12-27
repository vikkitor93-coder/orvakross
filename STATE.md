# Save format

Current save format version: **1**.

The live profile is stored on the device under the key `orvakross.profile.v1`. Export writes the same object to `save.json` inside the backup zip.

## Version 1

```json
{
  "format": "orvakross-save",
  "version": 1,
  "appVersion": "0.1.0",
  "build": 1,
  "settings": {
    "theme": "bright",
    "uiLanguage": "is",
    "puzzleLanguage": "is",
    "startScreen": "home",
    "tutorialDone": false
  },
  "campaign": { "completed": { "1": [1, 2] } },
  "daily": {
    "stars": { "20261227": 3 },
    "bestTimesMs": { "20261227": 84000 },
    "runs": {}
  },
  "stats": {},
  "awards": [],
  "achievements": [],
  "games": [],
  "matchCounter": 0,
  "devMode": false
}
```

- `settings.theme` is `bright` or `warm`.
- `campaign.completed` maps a pack number to the finished level numbers.
- `daily.stars` maps a date seed `YYYYMMDD` to 1, 2, or 3 stars.
- `daily.bestTimesMs` maps a date seed to the best solo finish time in milliseconds.
- `daily.runs` maps a date seed to a solo daily run. The run stores the full puzzle so a resume does not need the word list.
- `stats` holds totals only.
- `games` holds match objects, including the full puzzle, racks, locked cells, pending tiles, scores, seed, and strength.
- Each rack tile stores `slot`, the fixed rack position from 0 to 4. Older saves without `slot` get positions from their list order.
- `devMode` is ignored in release builds.
- Developer notes, captures and the error log are stored beside the save, not inside `save.json`. A debug export may add them under `dev/` in the zip.

## Version 0

Version 0 is the older shape used by the migration test. Settings and progress sit at the top level: `theme`, `uiLanguage`, `language` or `puzzleLanguage`, `campaignDone`, `dailyStars`, and `games` or `inProgress`.

Import of version 0 runs `migrateSave` and writes version 1.

## Rules for later changes

- Read every older version.
- Add a migration branch when the shape changes, then raise `GameConfig.saveFormatVersion`.
- Keep the seed formulas stable, or document the change. Saved games also store the full puzzle, so a resume does not need to regenerate the board.
- `HANDOFF.md` is generated from the real save at export time. Update `buildHandoff` when fields change.
- Do not put personal data in the save or the zip.
