"""Cuts the bundled fonts from their sources, all SIL OFL 1.1 from github.com/google/fonts:
fonts/DelaGothic-Pier.ttf (titles: Latin, Greek, Cyrillic, Vietnamese) and fonts/Commissioner-Greek.ttf
(Greek text; Mulish has no Greek).

Needs fonttools:  python3 tools/make_fonts.py <DelaGothicOne-Regular.ttf> <Commissioner-Variable.ttf>
"""
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

OUT = Path(__file__).resolve().parents[1] / "fonts"
KEEP = list(range(0x20, 0x7F)) + list(range(0xA0, 0x250)) + list(range(0x300, 0x324)) + list(range(0x370, 0x530)) \
    + list(range(0x1E00, 0x1F00)) + [0x2013, 0x2014, 0x2018, 0x2019, 0x201A, 0x201C, 0x201D, 0x201E, 0x2026]

for source, name in ((sys.argv[1], "DelaGothic-Pier.ttf"), (sys.argv[2], "Commissioner-Greek.ttf")):
    font = TTFont(source)
    options = subset.Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    s = subset.Subsetter(options)
    s.populate(unicodes=KEEP)
    s.subset(font)
    font.save(OUT / name)
    print(name, (OUT / name).stat().st_size // 1024, "KB")
