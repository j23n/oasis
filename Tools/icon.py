#!/usr/bin/env python3
"""Draws the app's icon in every size from Tools/icon.svg.

Usage: Tools/icon.py App/Oasis/Assets.xcassets/AppIcon.appiconset
Needs playwright with Chromium, and Pillow.
"""
import io
import json
import pathlib
import sys

from PIL import Image
from playwright.sync_api import sync_playwright

# Xcode's "All Sizes". One large picture is enough for the Home Screen, but Fitness has left the icon
# out for apps with only that one: https://developer.apple.com/forums/thread/761312
SIZES = [(20, 2), (20, 3), (29, 2), (29, 3), (38, 2), (38, 3), (40, 2), (40, 3), (60, 2), (60, 3),
         (64, 2), (64, 3), (68, 2), (76, 2), (83.5, 2)]

folder = pathlib.Path(sys.argv[1])
svg = pathlib.Path(__file__).with_name("icon.svg").read_text()
with sync_playwright() as playwright:
    browser = playwright.chromium.launch()
    page = browser.new_page(viewport={"width": 1024, "height": 1024})
    page.set_content(f"<style>* {{ margin: 0 }} svg {{ display: block; width: 1024px }}</style>{svg}")
    large = Image.open(io.BytesIO(page.screenshot())).convert("RGB")
    browser.close()

for old in folder.glob("*.png"):
    old.unlink()
large.save(folder / "AppIcon.png")
images = []
for size, scale in SIZES:
    name = f"AppIcon-{size}@{scale}x.png"
    side = int(size * scale)
    large.resize((side, side), Image.LANCZOS).save(folder / name)
    images.append({"filename": name, "idiom": "universal", "platform": "ios", "scale": f"{scale}x", "size": f"{size}x{size}"})
images.append({"filename": "AppIcon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"})
contents = {"images": images, "info": {"author": "xcode", "version": 1}}
(folder / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")
