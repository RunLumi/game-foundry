"""Cuts fonts/Commissioner-Vietnamese.ttf from Commissioner (SIL OFL 1.1, github.com/google/fonts,
ofl/commissioner). Sofia Sans has only some of the Vietnamese letters, so words were drawn from two
fonts; Vietnamese text now uses this one throughout. tests/test_one_font.gd checks it.

Needs fonttools:  python3 tools/make_vietnamese_font.py Commissioner-Variable.ttf
"""
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

OUT = Path(__file__).resolve().parents[1] / "fonts" / "Commissioner-Vietnamese.ttf"
KEEP = [*range(0x20, 0x7F), *range(0xA0, 0x180), 0x1A0, 0x1A1, 0x1AF, 0x1B0, *range(0x300, 0x324), *range(0x1E00, 0x1F00),
        0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2026, 0xD7]

font = TTFont(sys.argv[1])
options = subset.Options()
options.layout_features = ["*"]
options.name_IDs = ["*"]
cut = subset.Subsetter(options)
cut.populate(unicodes=KEEP)
cut.subset(font)
font.save(OUT)
print(OUT.name, OUT.stat().st_size // 1024, "KB", [(a.axisTag, a.minValue, a.maxValue) for a in font["fvar"].axes])
