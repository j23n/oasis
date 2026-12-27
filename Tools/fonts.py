#!/usr/bin/env python3
"""Cuts the variable fonts into the few styles the app uses. Usage: Tools/fonts.py <folder with the originals> App/Oasis/Fonts

The originals are Newsreader and Instrument Sans from github.com/google/fonts (ofl/newsreader and
ofl/instrumentsans). A fixed style draws the same everywhere, and Newsreader's large sizes need its
display cut. Needs fonttools.
"""
import pathlib
import sys

from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

STYLES = [
    ("Newsreader.ttf", "Oasis Display", "Regular", {"opsz": 60, "wght": 400}),
    ("Newsreader.ttf", "Oasis Text", "Regular", {"opsz": 18, "wght": 400}),
    ("InstrumentSans.ttf", "Oasis Sans", "Regular", {"wdth": 100, "wght": 400}),
    ("InstrumentSans.ttf", "Oasis Sans Medium", "Regular", {"wdth": 100, "wght": 500}),
    ("InstrumentSans.ttf", "Oasis Sans SemiBold", "Regular", {"wdth": 100, "wght": 600}),
]


def main():
    source, target = map(pathlib.Path, sys.argv[1:3])
    for file, family, style, place in STYLES:
        font = TTFont(source / file)
        axes = {axis.axisTag: min(max(place[axis.axisTag], axis.minValue), axis.maxValue) for axis in font["fvar"].axes}
        font = instantiateVariableFont(font, axes)
        postscript = f"{family.replace(' ', '')}-{style}"
        names = font["name"]
        for record in list(names.names):
            if record.nameID in (16, 17, 21, 22, 25):
                names.removeNames(nameID=record.nameID)
        for number, text in ((1, family), (2, style), (3, postscript), (4, family), (6, postscript)):
            names.setName(text, number, 3, 1, 0x409)
        if "STAT" in font:
            del font["STAT"]
        font.save(target / f"{postscript}.ttf")
        print(postscript, axes)


if __name__ == "__main__":
    main()
