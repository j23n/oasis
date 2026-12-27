#!/usr/bin/env python3
"""Turns the Berean Standard Bible's USFM files into the text files OasisCore bundles.

Usage: Tools/bible.py <folder with *.usfm> <output folder>

The USFM is BSB_usfm.zip from https://github.com/BSB-publishing/bsb2usfm/releases. The Bible text is
in the public domain. docs/bible.md describes the output.
"""
import pathlib
import re
import sys

HEADINGS = {"s1", "s2", "ms", "qa"}
SKIPPED = {"id", "toc1", "toc2", "toc3", "mt1", "r", "mr"}
# What a line of poetry or a list starts with.
LINES = {"q1": "", "q2": "\t", "qr": "\t", "li1": "", "li2": "\t", "lf": ""}
PARAGRAPHS = {"p", "m", "pmo", "pi1", "pc"}
NAMES = {"Psalm": "Psalms", "Song": "Song of Songs"}


def clean(text):
    text = re.sub(r"\\f .*?\\f\*", "", text)
    text = re.sub(r"\\\+?(?:nd|add|wj|fv) ?\*?", "", text)
    if "\\" in text:
        raise ValueError(f"unknown marker in: {text[:80]}")
    return re.sub(r"\s+", " ", text)


class Book:
    def __init__(self, source):
        self.code, self.name, self.out = None, None, []
        self.number, self.mark, self.text = None, None, ""
        self.paragraph = True
        text = source.read_text(encoding="utf-8-sig").replace("\r", "")
        for line in re.sub(r"\n(?!\\)", " ", text).split("\n"):
            self.line(line)
        self.flush()

    def flush(self):
        """Writes the verse so far. What follows a heading continues it."""
        if self.text.strip():
            self.out.append(f"{self.number}{self.mark}{self.text.strip()}")
            self.mark = "+"
        self.text = ""

    def verses(self, rest, lead):
        """Adds a line's text, which can hold any number of verses."""
        parts = re.split(r"\\v (\d+)(?:-\d+)? ?", rest)
        self.add(parts[0], lead)
        for number, body in zip(parts[1::2], parts[2::2]):
            self.flush()
            self.number, self.mark = int(number), "¶" if self.paragraph else "|"
            self.paragraph = False
            self.add(body, "")

    def add(self, text, lead):
        text = clean(text)
        if not text.strip():
            return
        if self.number is None:
            raise ValueError(f"{self.code}: text before a verse: {text[:60]}")
        self.text = self.text.rstrip() + lead + text.lstrip() if self.text else text.lstrip()
        self.paragraph = False

    def line(self, line):
        match = re.match(r"\\([a-z]+[0-9]*)(?: |$)(.*)$", line)
        if not match:
            if line.strip():
                raise ValueError(f"{self.code}: {line[:60]}")
            return
        tag, rest = match.groups()
        if tag == "id":
            self.code = rest[:3]
        elif tag == "h":
            self.name = NAMES.get(rest.strip(), rest.strip())
        elif tag == "c":
            self.flush()
            self.out.append(f"#{int(rest)}")
            self.number, self.paragraph = None, True
        elif tag in HEADINGS:
            self.flush()
            self.out.append("=" + clean(rest).strip())
            self.paragraph = True
        elif tag == "d":
            # A psalm's title belongs to verse 1, and is shown on its own.
            first = re.match(r"\\v (\d+) ", rest)
            self.flush()
            self.out.append("~" + clean(rest[first.end():] if first else rest).strip())
            if first:
                self.number, self.mark, self.paragraph = int(first.group(1)), "¶", False
        elif tag == "b" or tag in PARAGRAPHS:
            self.paragraph = True
            self.verses(rest, "\n")
        elif tag in LINES:
            self.verses(rest, "\n" + LINES[tag])
        elif tag == "v":
            self.verses(line, " ")
        elif tag not in SKIPPED:
            raise ValueError(f"{self.code}: unknown marker \\{tag}")


def main():
    source, target = map(pathlib.Path, sys.argv[1:3])
    target.mkdir(parents=True, exist_ok=True)
    books = {book.code: book for book in map(Book, sorted(source.glob("*.usfm")))}
    index = []
    for code in ORDER.split():
        book = books.pop(code)
        chapters = sum(line.startswith("#") for line in book.out)
        body = "\n".join(line.replace("\n", "⏎") for line in book.out)
        (target / f"{code}.txt").write_text(body + "\n", encoding="utf-8")
        index.append(f"{code}\t{book.name}\t{chapters}")
    if books:
        raise ValueError(f"books without a place: {sorted(books)}")
    (target / "books.txt").write_text("\n".join(index) + "\n", encoding="utf-8")


ORDER = """
GEN EXO LEV NUM DEU JOS JDG RUT 1SA 2SA 1KI 2KI 1CH 2CH EZR NEH EST JOB PSA PRO ECC SNG ISA JER LAM
EZK DAN HOS JOL AMO OBA JON MIC NAM HAB ZEP HAG ZEC MAL MAT MRK LUK JHN ACT ROM 1CO 2CO GAL EPH PHP
COL 1TH 2TH 1TI 2TI TIT PHM HEB JAS 1PE 2PE 1JN 2JN 3JN JUD REV
"""

if __name__ == "__main__":
    main()
