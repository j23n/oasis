# Oasis

A calm check-in app for iPhone, with a Christian twist. Four times a day it offers a few quiet minutes, and each finished check-in grows a tree in your oasis. If you miss one, nothing wilts.

**Status:** version 0.1, new and not on the App Store. You build it yourself.

## What it does

- **Four check-ins a day,** each with its own tree: an almond tree in the morning, a palm at midday, a pomegranate in the evening and a cedar at night. You choose the time, the steps, their order and how long each one takes.
- **Eight practices,** in a check-in or on their own: breath, scripture, silence, gratitude, journaling, prayer, learning a verse by heart and guided meditation.
- **The whole Bible** (Berean Standard Bible) without a connection: search, highlight in four colors, save, share and learn by heart.
- **A journal** with prompts, and a list of the people you pray for.
- **Reminders** at the times you chose, if you want them.
- **Mindful minutes** in Apple Health, if you want them. Oasis only writes there and never reads.
- **Voice or text:** the voice is one from your iPhone. The stream, the rain and the bell are made by a script in this repository.

There is no account, no tracking and no server. What you write is in one encrypted file on your iPhone, and you can export it in the app's settings.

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

`Packages/OasisCore` holds everything that isn't a screen: check-ins, trees, the Bible, the journal and the file. `App/Oasis` holds the screens and what talks to iOS. [docs/storage.md](docs/storage.md) describes the file and [docs/bible.md](docs/bible.md) the Bible text.

## License

The code is under the [Mozilla Public License 2.0](LICENSE). The Bible text is in the public domain. The fonts, Newsreader and Instrument Sans, are under the SIL Open Font License, in `App/Oasis/Licenses`.
