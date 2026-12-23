#!/usr/bin/env python3
"""game/fonts/signs_blank.ttf: empty glyphs for the diamond, star, coin, sigil (✦) and crest (⚑) signs. Labels use it before the other fallback
fonts, so the signs only keep their space and main.gd (_draw_signs) paints the icons there. Needs: pip install fonttools"""
import os
from fontTools.fontBuilder import FontBuilder
from fontTools.ttLib.tables._g_l_y_f import Glyph

names = [".notdef", "diamond", "star", "coin", "sigil", "crest"]
fb = FontBuilder(1000, isTTF=True)
fb.setupGlyphOrder(names)
fb.setupCharacterMap({0x25C6: "diamond", 0x2605: "star", 0x25CF: "coin", 0x2726: "sigil", 0x2691: "crest"})
fb.setupGlyf({n: Glyph() for n in names})
fb.setupHorizontalMetrics({n: (1100, 0) for n in names})
fb.setupHorizontalHeader(ascent=800, descent=-200)
fb.setupNameTable({"familyName": "Orc Lane Signs", "styleName": "Regular"})
fb.setupOS2(sTypoAscender=800, sTypoDescender=-200, usWinAscent=800, usWinDescent=200)
fb.setupPost()
fb.save(os.path.join(os.path.dirname(__file__), "../game/fonts/signs_blank.ttf"))
