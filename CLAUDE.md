@.apple-ci/claude/j23n.md
@.apple-ci/claude/apps.md

# Oasis

A calm check-in app for iPhone and Apple Watch, with a Christian twist. The README says what it does.

## What differs from the shared rules

- **No CI on GitHub.** Build, test and take pictures on the owner's Mac with the `make` commands below. In a session without a Mac, say what wasn't built.
- iPhone and its watch only, upright only, and always light. A dark look for the night isn't designed yet.

## Where things go

| Folder | What is in it |
| --- | --- |
| `Packages/OasisCore` | Everything that isn't a screen, without Apple-only frameworks, so that it is tested on Linux as well |
| `App/Oasis/Design` | Every color, font and distance (`Theme`), the controls, the trees and the sky |
| `App/Oasis/Services` | The store, reminders, Apple Health, sound and voice, and the Bible away from the main actor |
| `App/Oasis/Run` | A pause while it runs: `RunModel` keeps the time, `Steps` has a screen for each practice |
| `App/Oasis/Plan` | The reading plan: its cards, its pages, and Scripture when it reads the plan |
| `App/Oasis/Screens`, `Bible`, `Journal` | The other screens |
| `App/OasisWatch`, `App/OasisWatchWidgets` | The watch app and its watch-face widget. They share files of `Design` and `Services`, which `project.yml` names |
| `Tools` | Scripts that made the Bible text, the fonts, the sounds and the icon |

## Rules

- **It never scolds.** No streaks, no counts of missed days, nothing that wilts. Texts are warm, short and hopeful, and leave room for people who doubt.
- **Cream paper, white cards, forest green,** with one filled button on a screen. The time of day changes only the sky over the oasis. Steps with closed eyes are dark green. Serif for what is read, sans serif for the rest.
- A reading plan keeps a place and nothing else. It has no dates, and never says how long someone was away. Readings are cut at the Bible text's own headings (`Plan`).
- A timer never advances to another practice by itself. The current step waits for Next. A final practice can still finish on its own, and nobody is cut off while reading or typing.
- Praying has no end by the clock. Oasis asks once about a prayer whose time is over, and never shows how long ago a name came up.
- A step vibrates at its start and end, always. Only the breaths have a switch.
- The words of the Bible always come from the Bible text, never from `Content.swift`. The daily verse is a reference from `DailyLight.txt` ([docs/daily-light.md](docs/daily-light.md)). Lines that a guide speaks may quote it.
- On the watch a pause leaves out Scripture and learning by heart (`CheckIn.onWatch`), and the journal is only spoken. The iPhone owns everything: it sends a `WatchSnapshot`, and the watch sends a `Handover` for each thing that was finished and keeps it until the iPhone confirms it. A handover can come twice, late or while the iPhone is locked. The names to pray for never go into the library that the watch face reads.
- A reminder is only a nudge to begin. It never lists the steps or the minutes.
- A recording and its words stay on the iPhone. The words are added to an entry once, so that they stay away when someone deletes them. The recording is kept.
- The app asks for the microphone only when someone starts a recording.
- The app asks for notifications and for saving to Apple Health only after a finished pause or in the settings, once. It asks to read the day only in the journal.
- Apple Health gets one entry for a whole session, as long as the time that was really spent (`QuietTime`), and moods that someone chose. What is read there is shown in the journal and not kept, except for the one fact that someone adds to an entry. It never goes into a log.
- A day ends at 4 AM, or an hour before an earlier First Light (`Library.dayStart`), so a late night still belongs to the day before. Use `OasisStore.today` for anything that counts by day. Times and dates next to them stay those of the clock.
- In the code a pause is a `CheckIn`, and its names are only in `TimeOfDay`. The stored names never change.
- `LibraryFile` never writes over a file that it couldn't read. A change to the file has to open what earlier versions wrote ([docs/storage.md](docs/storage.md)).

## Commands

```sh
make test                              # Mac and Linux
make build                             # the app, unsigned
make test-app                          # taps through the app in the simulator
make screenshots                       # every screen, with made-up data. Look at them after changing a view
make screenshots SCREENS="night bible" # only these
TEXT_SIZE=accessibility-large make screenshots
make watch-screenshots                 # the same for the watch. SCREENS works here too
```
