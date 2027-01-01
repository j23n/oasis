# The daily verses

The verse on Today and in the scripture step comes from *Daily Light on the Daily Path*, a devotional that the Bagster family published around 1875. It has a morning and an evening page for every day of the year, February 29 included. Each page opens with one verse, and that verse is the one Oasis shows, unless it is heavy on its own. First Light and Midday Pause show the morning's, Examen and Entrust the evening's. Today shows it with or without a reading plan, and the watch has it one turn of the crown below the pause.

`Packages/OasisCore/Sources/OasisCore/DailyLight.txt` holds only the references, one line for each day: the month and day, the morning's passage and the evening's, separated by tabs.

```
01-01	PHP 3:13-14	DEU 31:8
```

Some pages open with judgment, violence, rebuke or despair, which the verses after it answer. On those 170 of 732 pages Oasis shows a gentler verse instead, nearly always from the same page and otherwise from the day's other one. `GENTLER` in `Tools/daily_light.py` lists them.

The words come from the Berean Standard Bible, so they differ from the book's King James text. Where the book quotes part of a verse, Oasis shows the whole verse. On October 17 and 18 the evening quotes the end of the Lord's Prayer, which the Berean text of Matthew 6:13 doesn't have, so the rest of that verse appears.

`Tools/daily_light.py` makes the file from `src/Daily_Light` in github.com/trueChristian/daily-light. It corrects the references that had a slip there, and lists them in `CORRECTIONS`. To change a day's verse, edit `GENTLER` and run the script again.
