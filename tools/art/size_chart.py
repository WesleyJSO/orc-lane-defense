#!/usr/bin/env python3
"""Picture of all units side by side at their drawn size: python3 tools/art/size_chart.py out.png"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

GAME = Path(__file__).resolve().parents[2] / "game"
sizes = json.loads((GAME / "data/unit_sizes.json").read_text())
units = json.loads((GAME / "data/atlas.json").read_text())["units"]
sheet = Image.open(GAME / "art/units.png").convert("RGBA")
names = {u["id"]: u["name"] for g in ("troops", "heroes", "orcs") for u in json.loads((GAME / "data/balance.json").read_text())[g]}
ROWS = [
    ("Troops", ["archer", "slinger", "crossbow", "mage", "militia", "spearman", "swordsman", "shield", "berserker", "knight"]),
    ("Heroes", ["captain", "ranger", "chaplain", "warlord", "sharpshooter", "sage", "champion", "stormcaller", "oracle"]),
    ("Orcs", ["goblin", "bomber", "orc_archer", "grunt", "shaman", "drummer", "shield_orc", "wolf_rider", "brute", "warboss"]),
]
PX = 34  # body radius of a 100% unit
W, ROW_H = 1800, 330


def font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(GAME / "fonts" / ("Grenze_700Bold.ttf" if bold else "BarlowSemiCondensed_600SemiBold.ttf")), size)


img = Image.new("RGB", (W, 90 + ROW_H * len(ROWS)), "#2b3037")
d = ImageDraw.Draw(img)
d.text((40, 22), "Size map: 100% = a normal soldier", font=font(44, True), fill="#f2ede2")
for n, (title, ids) in enumerate(ROWS):
    top = 90 + n * ROW_H
    mid = top + 165
    d.rectangle((24, top, W - 24, top + ROW_H - 16), fill="#59616b")
    d.text((40, top + 8), title, font=font(32, True), fill="#f2ede2")
    step = (W - 150) / max(len(ids), 7)
    for i, uid in enumerate(ids):
        x = 40 + step * (i + 0.5)
        r = PX * sizes["pct"][uid] / 100
        d.ellipse((x - PX, mid - PX, x + PX, mid + PX), outline="#9aa3ad", width=2)
        e = units["ids"][uid]
        s = round(units["size"] * r / e["k"])
        cell = sheet.crop((e["at"][0], e["at"][1], e["at"][0] + units["size"], e["at"][1] + units["size"])).resize((s, s), Image.LANCZOS)
        img.paste(cell, (round(x - s / 2), round(mid - s / 2)), cell)
        d.text((x, top + 262), names[uid], font=font(24), fill="#f2ede2", anchor="mm")
        d.text((x, top + 290), f"{sizes['pct'][uid]}%", font=font(26), fill="#ffc64a", anchor="mm")
img.save(sys.argv[1])
