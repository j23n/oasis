# What the app keeps

Everything but the sounds is in one file, `library.json`, in the app's Application Support folder. iOS encrypts it (complete protection), so it can't be read while the iPhone is locked. It is part of the iPhone's backups. The settings' "Everything" exports the same file, and with voice recordings a zip file that has them too.

| Key | What it is |
| --- | --- |
| `version` | 2. An app that finds a higher number changes nothing and asks to be updated. |
| `checkIns` | For each time of day: `minute` after midnight, `steps` in order, `minutes` for steps whose length was changed, `reminds`, `speaks`, and `followsPlan` if its Scripture reads the plan |
| `name` | How the app greets the person, if they gave one |
| `visits` | Finished pauses, as `day` ("2026-12-27") and `time`. One from after midnight has the day before, until 4 AM |
| `entries` | The journal: `id`, `kind` (`journal` or `gratitude`), `title`, `text`, `date`, and if there are any `recording` (`file`, its length in `seconds`, and `isWrittenOut` once its words are in the `text`), `verse`, `mood` (`pleasantness` from -3 to 3, `words`, `causes`) and `fact` (what came from Apple Health: `kind`, `title`, `detail`, `question`) |
| `draft` | What is being written in the journal, like an entry |
| `prayers` | The people to pray for: `id`, `name`, and their `prayers` from the first to the latest. Only the latest can be open. Each has `id`, `ask` (may be empty), `span` (`today`, `while`, `until`, `always`), and if there are any `until` (the last day it comes up), `asked` (the day Oasis asked how it is), `prayed` (when it last came up, only to choose who is next), `outcome` (`answered`, `rested`), `ended` (the day) and `note` |
| `highlights` | The bookmarks: a color (`joy`, `peace`, `growth`, `love`) for each verse, such as `"PSA.23.3": "peace"` |
| `learning` | The bookmarks to learn by heart, with `level` and the day each is `due` |
| `place` | Where the Bible was open |
| `bibleTextSize`, `ambience`, `prompt` | The text size, the background sound, and which prompt is next |
| `plan` | The reading plan that is open: a book's code, `gospels`, `new-testament`, `bible` or `bible-mixed`. Missing without one |
| `planPlaces` | For each plan that was begun: `next`, the verse to go on from (missing when the plan is finished), `last`, what was read last, and its `day` |

The recordings are in the folder `Recordings` beside it, as AAC sound in `.m4a` files that are named by a UUID. They have the same protection. An entry may have a recording and no text. When an entry or its recording is deleted, the file goes as soon as the library is saved.

An entry without a `kind` comes from an earlier version. It is `gratitude` when its title is "Thankful for".

Earlier versions also wrote `saved`, a list of verses without a color. They open as `joy` bookmarks, and so does a verse in `learning` that has no color.

Version 1 kept only a name and `answered` for each person. Such a name opens as a prayer for a while, and its four weeks start when the prayers are first shown.

Verses are written as book, chapter and verse, with the book codes of USFM.

A file that can't be read is never written over. The app says so and offers to keep it, as `library-damaged-<time>.json`, and to start with a new one.

## The watch

The watch has a `library.json` of its own, in a folder that its watch-face widget can read as well. It holds the pauses and the finished days, which come from the iPhone, and nothing that was said or chosen in the journal.

The people to pray for are in a second `library.json`, in the folder `People`, which the widget can't read and which is closed while the watch is locked. Only open prayers come from the iPhone: at most 50 people, and the first 120 letters of what is asked. A change to a prayer (`PrayerChange`) names the prayer's id, so that one which arrives late, twice or in another order can't end a newer prayer.

What was finished on the watch waits in its folder `For the iPhone`, as one small file for each and its sound beside it, until the iPhone confirms that it has it. On the iPhone it goes through the folder `From the watch`, because it can arrive while the iPhone is locked and `library.json` can't be read. Files there can be written at any time, and be read only while the iPhone is unlocked.

What Apple Health may give and get, which offers were made and if breaths vibrate is in UserDefaults, because it belongs to this iPhone.
