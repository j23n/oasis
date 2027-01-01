# Oasis

A calm app for iPhone, with a Christian twist. Four times a day it offers a pause of a few quiet minutes, and each finished pause grows a tree in your oasis. If you miss one, nothing wilts.

**Status:** version 0.1, new and not on the App Store. You build it yourself.

## What it does

- **Four pauses a day,** each with its own tree: First Light (an almond tree), Midday Pause (a palm), Examen (a pomegranate) and Entrust (a cedar). You choose the time, the steps, their order and how long each one takes. The day ends at 4 AM, so Entrust waits for a late night.
- **Eight practices,** in a pause or on their own: breathwork, scripture, silence, gratitude, journaling, prayer, learning a verse by heart and guided meditation. The phone vibrates at the start and end of each step and, if you like, with each breath. Between practices, you choose when to move on.
- **The whole Bible** (Berean Standard Bible) without a connection: search, bookmark in four colors, share, and learn any bookmark by heart in four levels.
- **A verse for each morning and evening** of the year, from [Daily Light on the Daily Path](docs/daily-light.md).
- **A journal** with prompts, a page for gratitude, your mood if you like, and a list of the people you pray for.
- **Say it instead:** an entry can hold a voice recording. Your iPhone writes the words into the entry, where you can change them. In a language that it can’t write out, the recording stays as it is.
- **Your day in the journal:** a walk, your sleep, time in daylight or a mood from Apple Health can become a question to write about. You choose what Oasis may read. It looks when you open the journal, and keeps only what you add to an entry.
- **Reminders** at the times you chose, if you want them.
- **Apple Health,** if you want it: Oasis saves mindful minutes and your mood there.
- **Voice or text:** the voice is one from your iPhone. The stream, the rain and the bell are made by a script in this repository.

There is no account, no tracking and no server. What you write is in one encrypted file on your iPhone, with your recordings next to it, and you can export both in the app's settings.

## What isn't built yet

- Sync between devices, and an app for iPad or Mac
- A dark look for the night
- Apple's Journaling Suggestions
- Recorded voices for the guided meditations
- Importing an exported file

## Get it

You need a Mac with Xcode 26 or later and `brew install xcodegen`.

```sh
git pull
xcodegen
open *.xcodeproj
```

Then choose your iPhone in Xcode and press Run. The option `-demo YES` in the scheme opens the app with made-up data, which is never saved.

## Work on it

```sh
make test          # the core's tests, on a Mac or Linux
make build         # the app, unsigned
make test-app      # taps through the app in the simulator
make screenshots   # a picture of every screen, with made-up data
```

[docs/session-ui.svg](docs/session-ui.svg) is an illustrative canvas of the session states, not a simulator capture. Its journal page is from before the voice recordings.

`Packages/OasisCore` holds everything that isn't a screen: pauses, trees, moods, the Bible, the journal and the file. `App/Oasis` holds the screens and what talks to iOS. [docs/storage.md](docs/storage.md) describes the file, [docs/bible.md](docs/bible.md) the Bible text and [docs/daily-light.md](docs/daily-light.md) the daily verses.

## License

The code is under the [Mozilla Public License 2.0](LICENSE). The Bible text is in the public domain. The fonts, Newsreader and Instrument Sans, are under the SIL Open Font License, in `App/Oasis/Licenses`.
