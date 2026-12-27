# What the app keeps

Everything is in one file, `library.json`, in the app's Application Support folder. iOS encrypts it (complete protection), so it can't be read while the iPhone is locked. It is part of the iPhone's backups. The settings' "Everything" exports the same file.

| Key | What it is |
| --- | --- |
| `version` | 1. An app that finds a higher number changes nothing and asks to be updated. |
| `checkIns` | For each time of day: `minute` after midnight, `steps` in order, `minutes` for steps whose length was changed, `reminds`, `speaks` |
| `visits` | Finished check-ins, as `day` ("2026-12-27") and `time` |
| `entries` | The journal: `id`, `title`, `text`, `date`, and `verse` if there is one |
| `prayers` | Names to pray for, and if the prayer was `answered` |
| `highlights` | A color (`joy`, `peace`, `growth`, `love`) for each verse, such as `"PSA.23.3": "peace"` |
| `saved` | Saved verses |
| `learning` | Verses to learn by heart, with `level` and the day each is `due` |
| `place` | Where the Bible was open |
| `bibleTextSize`, `ambience`, `prompt` | The text size, the background sound, and which prompt is next |

Verses are written as book, chapter and verse, with the book codes of USFM.

A file that can't be read is never written over. The app says so and offers to keep it, as `library-damaged-<time>.json`, and to start with a new one.

If Apple Health is on, and which offers were made, is in UserDefaults, because it belongs to this iPhone.
