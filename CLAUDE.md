@.apple-ci/claude/j23n.md
@.apple-ci/claude/apps.md

# Oasis

A calm check-in app for iPhone, with a Christian twist. The README says what it does.

## What differs from the shared rules

- **No CI on GitHub.** Build, test and take pictures on the owner's Mac with the `make` commands below. In a session without a Mac, say what wasn't built.
- iPhone only, upright only, and always light. A dark look for the night isn't designed yet.

## Where things go

| Folder | What is in it |
| --- | --- |
| `Packages/OasisCore` | Everything that isn't a screen, without Apple-only frameworks, so that it is tested on Linux as well |
| `App/Oasis/Design` | Every color, font and distance (`Theme`), the controls, the trees and the sky |
| `App/Oasis/Services` | The store, reminders, Apple Health, sound and voice, and the Bible away from the main actor |
| `App/Oasis/Run` | A check-in while it runs: `RunModel` keeps the time, `Steps` has a screen for each practice |
| `App/Oasis/Screens`, `Bible`, `Journal` | The other screens |
| `Tools` | Scripts that made the Bible text, the fonts and the sounds |

## Rules

- **It never scolds.** No streaks, no counts of missed days, nothing that wilts. Texts are warm, short and hopeful, and leave room for people who doubt.
- **White screens, one strong color for each time of day,** one filled button on a screen. Serif for what is read, sans serif for the rest.
- Nobody is cut off: steps without a clock say "No rush" when their time is over.
- The words of the Bible always come from the Bible text, never from `Content.swift`. Lines that a guide speaks may quote it.
- The app asks for notifications and for Apple Health only after a finished check-in or in the settings, once.
- Apple Health gets only time that was really spent (`QuietTime`), and nothing is read from it.
- `LibraryFile` never writes over a file that it couldn't read. A change to the file has to open what earlier versions wrote ([docs/storage.md](docs/storage.md)).

## Commands

```sh
make test                              # Mac and Linux
make build                             # the app, unsigned
make test-app                          # taps through the app in the simulator
make screenshots                       # every screen, with made-up data. Look at them after changing a view
make screenshots SCREENS="night bible" # only these
TEXT_SIZE=accessibility-large make screenshots
```
