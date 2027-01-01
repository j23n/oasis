#!/usr/bin/env python3
"""Turns Daily Light on the Daily Path into the list of passages OasisCore bundles.

Usage: Tools/daily_light.py <Daily_Light> Packages/OasisCore/Sources/OasisCore/DailyLight.txt

The source is src/Daily_Light from https://github.com/trueChristian/daily-light. Only the reference of
the verse that opens each morning and evening is taken, never the text. docs/daily-light.md describes
the output.
"""
import pathlib
import re
import sys

BOOKS = dict(pair.split("=") for pair in """
Gen=GEN Exo=EXO Lev=LEV Num=NUM Deut=DEU Josh=JOS Judg=JDG Ruth=RUT 1Sam=1SA 2Sam=2SA 1Kgs=1KI 2Kgs=2KI
1Chr=1CH 2Chr=2CH Ezra=EZR Neh=NEH Esth=EST Job=JOB Psa=PSA Pro=PRO Prov=PRO Eccl=ECC Song=SNG Isa=ISA Jer=JER
Lam=LAM Ezek=EZK Dan=DAN Hos=HOS Amos=AMO Jon=JON Mic=MIC Nah=NAM Zeph=ZEP Hag=HAG Zech=ZEC Mal=MAL Matt=MAT
Mark=MRK Luke=LUK John=JHN Acts=ACT Rom=ROM 1Cor=1CO 2Cor=2CO Gal=GAL Eph=EPH Phl=PHP Phil=PHP Col=COL
1Thes=1TH 2Thes=2TH 1Tim=1TI 2Tim=2TI Tit=TIT Heb=HEB Jas=JAS James=JAS 1Pet=1PE 2Pet=2PE 1John=1JN Jude=JUD
Rev=REV
""".split())
MONTHS = ["january", "february", "march", "april", "may", "june", "july", "august", "september", "october",
          "november", "december"]
# Where the source's reference has a slip, or leaves out a verse it quotes. Found by comparing each
# opening verse with the King James Bible.
CORRECTIONS = {
    "01-12 morning": "JUD 1:25",  # Jude 25
    "02-20 morning": "ISA 53:11",  # Isa 3:11
    "03-05 morning": "ISA 38:14",  # Psa 38:14
    "03-10 evening": "SNG 2:16",  # Matt 18:20
    "03-26 morning": "MAT 25:14-15",  # Matt 23:14,13
    "04-09 evening": "ISA 63:7",  # Isa 43:7
    "04-16 morning": "PSA 31:22",  # Psa 31:32
    "04-20 morning": "DEU 13:17",  # Deut 13:1,7
    "04-23 morning": "PSA 18:18",  # Psa 18:8
    "06-19 morning": "HEB 12:14",  # Heb 2:14
    "06-19 evening": "REV 3:18",  # Rev 318
    "07-14 evening": "3JN 1:14",  # 21 John 14
    "07-17 morning": "JON 4:2",  # John 4:2
    "07-22 evening": "JUD 1:21",  # Jude 21
    "09-01 morning": "GAL 5:22-23",  # Gal 5:22
    "10-01 morning": "GAL 5:22-23",  # Gal 5:22
    "11-22 morning": "JUD 1:20",  # Jude 20
    "12-13 morning": "2TI 2:1",  # 2 Tim 21
}


def opening(references, key):
    if key in CORRECTIONS:
        return CORRECTIONS[key]
    first = references.split(";")[0].strip()
    match = re.fullmatch(r"([1-3]? ?[A-Za-z]+) (\d+):(\d+)(?:[,-](\d+))?", first)
    if not match:
        raise ValueError(f"unknown reference on {key}: {first}")
    book, chapter, verse, last = match.groups()
    return f"{BOOKS[book.replace(' ', '')]} {chapter}:{verse}" + (f"-{last}" if last else "")


def main(source, output):
    days = []
    for line in pathlib.Path(source).read_text(encoding="utf-8").splitlines():
        _, name, _, morning, _, evening = line.split("|")
        month, day = name.split("-")
        date = f"{MONTHS.index(month) + 1:02}-{int(day):02}"
        days.append(f"{date}\t{opening(morning, date + ' morning')}\t{opening(evening, date + ' evening')}\n")
    if len(days) != 366:
        raise ValueError(f"{len(days)} days")
    pathlib.Path(output).write_text("".join(sorted(days)), encoding="utf-8")


if __name__ == "__main__":
    main(*sys.argv[1:])
