"""Cuts fonts/GFSDidot-Greek.ttf (Greek titles) and fonts/Commissioner-Wide.ttf (Greek, Vietnamese and Ukrainian
text: Jost has only some of these letters) from GFS Didot and Commissioner, both SIL OFL 1.1,
github.com/google/fonts.

Needs fonttools:  python3 tools/make_extra_fonts.py <GFSDidot-Regular.ttf> <Commissioner-Variable.ttf>
"""
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

OUT = Path(__file__).resolve().parents[1] / "fonts"
KEEP = list(range(0x20, 0x7F)) + list(range(0xA0, 0x180)) + [0x1A0, 0x1A1, 0x1AF, 0x1B0] + list(range(0x300, 0x324)) + list(range(0x1E00, 0x1F00)) + list(range(0x370, 0x530)) + [0x2013, 0x2014, 0x2018, 0x2019, 0x201C, 0x201D, 0x2026]

for source, name in ((sys.argv[1], "GFSDidot-Greek.ttf"), (sys.argv[2], "Commissioner-Wide.ttf")):
    font = TTFont(source)
    options = subset.Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    s = subset.Subsetter(options)
    s.populate(unicodes=KEEP)
    s.subset(font)
    font.save(OUT / name)
    print(name, (OUT / name).stat().st_size // 1024, "KB", "axes", [a.axisTag for a in font["fvar"].axes] if "fvar" in font else [])
