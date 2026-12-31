"""Cuts fonts/Vollkorn-Titles.ttf (Greek and Cyrillic titles; Young Serif has only Latin letters) from
Vollkorn-Variable.ttf, SIL OFL 1.1, github.com/google/fonts.
Needs fonttools:  python3 tools/make_fonts.py <Vollkorn-Variable.ttf>"""
import sys
from pathlib import Path
from fontTools import subset
from fontTools.ttLib import TTFont

OUT = Path(__file__).resolve().parents[1] / "fonts" / "Vollkorn-Titles.ttf"
font = TTFont(sys.argv[1])
options = subset.Options()
options.layout_features = ["*"]
options.name_IDs = ["*"]
s = subset.Subsetter(options)
s.populate(unicodes=list(range(0x20, 0x7F)) + list(range(0xA0, 0x100)) + list(range(0x370, 0x530)) + list(range(0x2010, 0x2040)))
s.subset(font)
font.save(OUT)
print(OUT.name, OUT.stat().st_size // 1024, "KB")
