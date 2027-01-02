"""Build the small Chinese fonts the game bundles (iOS gives Godot no readable Chinese font).

Takes the Noto Sans SC / TC variable fonts (SIL OFL 1.1, from github.com/google/fonts), fixes
the weight at 500 and keeps only the characters the game's Chinese text uses, plus ASCII and
the language names written in Han characters. Rerun after changing i18n/ui/zh_Hans.json or
zh_Hant.json. Ship fonts/OFL-NotoSansCJK.txt (the licence) with the result.

Needs fonttools on the build machine only:
  python tools/make_cjk_fonts.py --sc "NotoSansSC[wght].ttf" --tc "NotoSansTC[wght].ttf"
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

GAME = Path(__file__).resolve().parents[1]
ASCII = "".join(chr(c) for c in range(0x20, 0x7F))
EXTRA = "…·—–‘’“”×简体中文繁體日本語"
TARGETS = {"sc": ("zh_Hans", "NotoSansSC-Cassino.ttf"), "tc": ("zh_Hant", "NotoSansTC-Cassino.ttf")}


def used_text(lang: str) -> str:
    table = json.loads((GAME / "i18n" / "ui" / f"{lang}.json").read_text(encoding="utf-8"))
    return ASCII + EXTRA + "".join(table.values())


def build(source: Path, lang: str, out_name: str) -> Path:
    from fontTools import subset
    from fontTools.ttLib import TTFont
    from fontTools.varLib import instancer

    font = TTFont(source)
    if "fvar" in font:
        font = instancer.instantiateVariableFont(font, {"wght": 500})
    options = subset.Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    options.notdef_outline = True
    subsetter = subset.Subsetter(options)
    subsetter.populate(text=used_text(lang))
    subsetter.subset(font)
    out = GAME / "fonts" / out_name
    font.save(out)
    return out


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--sc", type=Path, required=True, help="Noto Sans SC variable font")
    parser.add_argument("--tc", type=Path, required=True, help="Noto Sans TC variable font")
    args = parser.parse_args()
    for key, source in (("sc", args.sc), ("tc", args.tc)):
        lang, name = TARGETS[key]
        out = build(source, lang, name)
        print(f"{out.relative_to(GAME).as_posix()}: {out.stat().st_size // 1024} KB for {lang}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
