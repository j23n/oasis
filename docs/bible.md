# The Bible text

`Packages/OasisCore/Sources/OasisCore/Bible` holds the Berean Standard Bible, one text file for each book, and `books.txt` with the code, the name and the number of chapters of each. The text is in the public domain.

`Tools/bible.py` makes the files from the official USFM release (`BSB_usfm.zip`, github.com/BSB-publishing/bsb2usfm). It leaves out footnotes and cross references. Sixteen verse numbers have no text, as in the original, because the oldest manuscripts don't have them.

Each line of a file is one of these:

| Starts with | Meaning |
| --- | --- |
| `#3` | Chapter 3 begins |
| `=` | A heading |
| `~` | The title that a psalm came with |
| `16¶` | Verse 16, which starts a paragraph |
| `16\|` | Verse 16, which goes on in the same paragraph |
| `16+` | The rest of verse 16, after a heading |

Inside a verse, `⏎` starts a new line of poetry, and a tab after it means that the line is indented.

A verse shown outside the Bible's own pages leaves out a quotation mark whose partner is in another verse (`Bible.pairedQuotes`). The files keep them all.
