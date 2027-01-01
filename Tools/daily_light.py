#!/usr/bin/env python3
"""Turns Daily Light on the Daily Path into the list of passages OasisCore bundles.

Usage: Tools/daily_light.py <Daily_Light> Packages/OasisCore/Sources/OasisCore/DailyLight.txt

The source is src/Daily_Light from https://github.com/trueChristian/daily-light. Only the reference of
one verse for each morning and evening is taken, never the text. docs/daily-light.md describes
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
# Where the opening verse is heavy on its own, a gentler one, nearly always from the same page and otherwise
# from the day's other one. Each was picked by reading the Berean text.
GENTLER = {
    "01-05 morning": "MAT 11:28",
    "01-12 evening": "JHN 14:27",
    "01-14 evening": "JHN 15:9",
    "01-18 morning": "GEN 1:27",
    "01-19 evening": "ROM 3:24",
    "01-19 morning": "2CO 4:7",
    "01-21 evening": "MAT 5:5",
    "01-21 morning": "HEB 12:12",
    "01-23 evening": "PSA 62:5-6",
    "01-24 evening": "JHN 15:8",
    "01-27 evening": "JHN 12:26",
    "01-31 evening": "ROM 8:31",
    "01-31 morning": "ROM 8:37",
    "02-04 evening": "1TH 5:14",
    "02-05 evening": "MAT 13:43",
    "02-09 evening": "HEB 4:9-10",
    "02-09 morning": "REV 7:17",
    "02-15 evening": "PSA 93:4",
    "02-15 morning": "2CO 5:19",
    "02-16 evening": "PSA 38:9",
    "02-17 morning": "2CO 4:17",
    "02-18 morning": "PSA 4:6",
    "02-19 evening": "1TH 4:17",
    "02-20 evening": "LUK 22:32",
    "02-23 evening": "1JN 4:9",
    "02-23 morning": "HEB 10:22",
    "02-24 evening": "ISA 64:8",
    "02-25 morning": "EPH 6:10",
    "03-05 morning": "PSA 61:1",
    "03-06 evening": "PSA 37:23-24",
    "03-13 evening": "PSA 55:22",
    "03-16 morning": "PSA 102:27",
    "03-17 morning": "EPH 1:6",
    "03-18 morning": "TIT 2:13",
    "03-19 evening": "PSA 119:49",
    "03-19 morning": "JHN 1:16",
    "03-21 evening": "2CO 1:3",
    "03-21 morning": "ISA 41:10",
    "03-22 evening": "ISA 32:17",
    "03-22 morning": "EPH 5:10",
    "03-28 morning": "ISA 40:29",
    "03-30 evening": "ISA 49:15",
    "03-31 evening": "1JN 4:7",
    "04-02 evening": "LUK 12:37",
    "04-02 morning": "2CO 6:18",
    "04-03 evening": "1TI 2:4",
    "04-10 evening": "COL 2:10",
    "04-12 evening": "2CO 3:18",
    "04-12 morning": "ACT 13:39",
    "04-15 evening": "MAT 11:29",
    "04-15 morning": "ROM 8:39",
    "04-19 evening": "MRK 5:19",
    "04-20 evening": "MAT 14:27",
    "04-20 morning": "1JN 3:2",
    "04-22 morning": "EPH 1:6",
    "04-23 evening": "PSA 23:3",
    "04-27 morning": "HEB 10:35",
    "05-06 evening": "LUK 24:36",
    "05-07 evening": "PSA 57:1",
    "05-07 morning": "PSA 112:7",
    "05-08 morning": "ISA 42:1",
    "05-10 evening": "HEB 13:8",
    "05-10 morning": "1CO 15:57",
    "05-11 morning": "ROM 13:11",
    "05-12 evening": "1JN 4:9",
    "05-13 evening": "ISA 40:29",
    "05-14 evening": "ROM 8:33",
    "05-14 morning": "JHN 16:33",
    "05-24 evening": "ISA 57:18",
    "05-25 evening": "JHN 10:14",
    "05-29 morning": "1CO 6:20",
    "05-30 morning": "ISA 60:19",
    "06-03 morning": "2PE 3:18",
    "06-05 morning": "EPH 2:10",
    "06-07 evening": "PSA 103:2",
    "06-09 evening": "ISA 50:4",
    "06-10 morning": "1CO 6:11",
    "06-12 evening": "EPH 4:23-24",
    "06-12 morning": "ISA 43:2",
    "06-16 morning": "COL 4:6",
    "06-19 evening": "JHN 16:33",
    "06-21 evening": "ISA 59:1",
    "06-21 morning": "EPH 4:32",
    "06-25 evening": "ISA 9:6",
    "06-27 evening": "JOB 22:21",
    "06-27 morning": "REV 7:17",
    "06-28 evening": "PSA 119:103",
    "06-30 morning": "PSA 103:13-14",
    "07-02 morning": "EPH 2:19",
    "07-03 morning": "GAL 3:29",
    "07-07 morning": "2CO 12:9",
    "07-08 evening": "1JN 1:3",
    "07-09 evening": "JER 32:19",
    "07-14 morning": "PRO 4:23",
    "07-18 evening": "2CO 9:7",
    "07-21 evening": "HEB 10:20",
    "07-22 morning": "HEB 7:25",
    "07-23 morning": "JAS 5:8",
    "07-25 morning": "1JN 3:19",
    "07-27 evening": "PSA 118:8",
    "07-27 morning": "COL 1:15",
    "07-29 morning": "ISA 25:9",
    "07-31 morning": "ISA 55:4",
    "08-02 evening": "PSA 98:1",
    "08-02 morning": "2TI 1:9",
    "08-03 evening": "JAS 1:12",
    "08-04 morning": "JHN 15:13",
    "08-05 evening": "PSA 131:2",
    "08-06 morning": "JER 29:11",
    "08-09 evening": "PSA 107:9",
    "08-11 morning": "2TI 1:7",
    "08-17 evening": "ISA 40:8",
    "08-20 evening": "ISA 40:29",
    "08-21 evening": "PSA 32:8",
    "08-24 evening": "PRO 11:25",
    "08-27 evening": "COL 3:2",
    "08-28 morning": "ROM 8:37",
    "08-31 morning": "1CO 6:11",
    "09-01 evening": "MAT 11:29",
    "09-03 evening": "EPH 6:10",
    "09-05 evening": "PSA 36:7",
    "09-06 evening": "PSA 130:5-6",
    "09-08 morning": "1SA 16:7",
    "09-09 evening": "PSA 94:18",
    "09-12 evening": "PSA 118:6",
    "09-13 evening": "1PE 3:4",
    "09-15 evening": "EPH 4:15",
    "09-22 evening": "PSA 31:16",
    "09-25 evening": "LAM 3:26",
    "09-27 evening": "ISA 64:8",
    "10-02 evening": "1CO 15:10",
    "10-02 morning": "PSA 103:12",
    "10-06 evening": "1SA 3:9",
    "10-09 morning": "ROM 15:4",
    "10-11 morning": "PSA 145:18",
    "10-18 morning": "EZK 36:25",
    "10-24 morning": "PSA 43:5",
    "10-25 evening": "2PE 3:13",
    "10-26 evening": "GAL 5:25",
    "10-26 morning": "MAT 10:31",
    "10-27 evening": "MAT 5:3",
    "10-28 evening": "EPH 6:15",
    "10-29 evening": "PSA 34:4",
    "11-05 evening": "1JN 2:17",
    "11-08 evening": "ISA 41:10",
    "11-10 evening": "LAM 3:26",
    "11-11 morning": "PSA 43:3",
    "11-12 morning": "PSA 147:3",
    "11-14 evening": "ISA 43:2",
    "11-17 evening": "GAL 6:9",
    "11-18 morning": "PSA 103:14",
    "11-26 evening": "MAT 11:28",
    "11-27 evening": "2CO 4:6",
    "11-28 evening": "JHN 14:1",
    "11-28 morning": "EPH 2:8",
    "11-30 evening": "ROM 15:13",
    "12-04 evening": "PSA 55:6",
    "12-05 evening": "PSA 33:18",
    "12-05 morning": "JOB 23:10",
    "12-08 evening": "PSA 16:9",
    "12-09 evening": "JHN 14:2",
    "12-13 evening": "ISA 26:12",
    "12-14 evening": "ACT 13:22",
    "12-17 evening": "PHP 2:15",
    "12-20 evening": "MAT 19:26",
    "12-21 evening": "PSA 145:9",
    "12-22 evening": "TIT 2:11",
    "12-24 morning": "GAL 5:25",
    "12-29 evening": "JER 29:11",
    "12-30 evening": "PRO 4:12",
}


def verse(references, key):
    if key in GENTLER:
        return GENTLER[key]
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
        days.append(f"{date}\t{verse(morning, date + ' morning')}\t{verse(evening, date + ' evening')}\n")
    if len(days) != 366:
        raise ValueError(f"{len(days)} days")
    pathlib.Path(output).write_text("".join(sorted(days)), encoding="utf-8")


if __name__ == "__main__":
    main(*sys.argv[1:])
