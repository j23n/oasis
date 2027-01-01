# What the app keeps

Everything is in one file, `library.json`, in the app's Application Support folder. iOS encrypts it (complete protection), so it can't be read while the iPhone is locked. It is part of the iPhone's backups. The settings' "Everything" exports the same file.

| Key | What it is |
| --- | --- |
| `version` | 1. An app that finds a higher number changes nothing and asks to be updated. |
| `checkIns` | For each time of day: `minute` after midnight, `steps` in order, `minutes` for steps whose length was changed, `reminds`, `speaks`, and `followsPlan` if its Scripture reads the plan |
| `name` | How the app greets the person, if they gave one |
| `visits` | Finished pauses, as `day` ("2026-12-27") and `time`. One from after midnight has the day before, until 4 AM |
| `entries` | The journal: `id`, `title`, `text`, `date`, and if there are any `verse`, `mood` (`pleasantness` from -3 to 3, `words`, `causes`) and `fact` (what came from Apple Health: `kind`, `title`, `detail`, `question`) |
| `draft` | What is being written in the journal, like an entry |
| `prayers` | Names to pray for, and if the prayer was `answered` |
| `highlights` | The bookmarks: a color (`joy`, `peace`, `growth`, `love`) for each verse, such as `"PSA.23.3": "peace"` |
| `learning` | The bookmarks to learn by heart, with `level` and the day each is `due` |
| `place` | Where the Bible was open |
| `bibleTextSize`, `ambience`, `prompt` | The text size, the background sound, and which prompt is next |
| `plan` | The reading plan that is open: a book's code, `gospels`, `new-testament`, `bible` or `bible-mixed`. Missing without one |
| `planPlaces` | For each plan that was begun: `next`, the verse to go on from (missing when the plan is finished), `last`, what was read last, and its `day` |

Earlier versions also wrote `saved`, a list of verses without a color. They open as `joy` bookmarks, and so does a verse in `learning` that has no color.

Verses are written as book, chapter and verse, with the book codes of USFM.

A file that can't be read is never written over. The app says so and offers to keep it, as `library-damaged-<time>.json`, and to start with a new one.

What Apple Health may give and get, which offers were made and if breaths vibrate is in UserDefaults, because it belongs to this iPhone.
