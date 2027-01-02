"""Check every language table and build i18n/strings.csv for Godot.

Source: i18n/ui/en.json maps each English string to itself. A translation is
i18n/ui/<godot-locale>.json with the same keys. Godot turns the CSV into .translation files
on import; this script also keeps the translation list in project.godot.

Usage: python tools/i18n_build.py           validate, then build
       python tools/i18n_build.py --check   validate only
"""
from __future__ import annotations

import csv
import io
import json
import re
import sys
from pathlib import Path

GAME = Path(__file__).resolve().parents[1]
UI = GAME / "i18n" / "ui"
CSV = GAME / "i18n" / "strings.csv"
PROJECT = GAME / "project.godot"
MARK = re.compile(r"\{[a-z_]+\}|%0?\d*[ds]")
BARRED = {"vi", "vi_VN"}  # the owner's rule: nothing for players is in Vietnamese


def problems(lang: str, source: dict[str, str], table: dict) -> list[str]:
    out = []
    for key, english in source.items():
        value = table.get(key)
        if not isinstance(value, str) or not value.strip():
            out.append(f"{lang}: missing {key!r}")
            continue
        # {name} marks may move within a sentence; each must appear as often as in English.
        if sorted(MARK.findall(value)) != sorted(MARK.findall(english)):
            out.append(f"{lang}: marks differ in {key!r}: {value!r}")
        if len(value) > max(3 * len(english), len(english) + 30):
            out.append(f"{lang}: too long for {key!r} ({len(value)} characters)")
    out += [f"{lang}: unknown key {key!r}" for key in table if key not in source]
    return out


def main() -> int:
    source = json.loads((UI / "en.json").read_text(encoding="utf-8"))
    tables = {"en": source}
    errors: list[str] = []
    for path in sorted(UI.glob("*.json")):
        lang = path.stem
        if lang == "en":
            continue
        if lang in BARRED:
            errors.append(f"{lang}: this language is not shipped")
            continue
        tables[lang] = json.loads(path.read_text(encoding="utf-8"))
        errors += problems(lang, source, tables[lang])
    for line in errors[:60]:
        print("FAIL", line)
    if errors:
        print(f"{len(errors)} problem(s)")
        return 1
    if "--check" in sys.argv:
        print(f"{len(tables)} language(s), {len(source)} strings: ok")
        return 0
    out = io.StringIO()
    writer = csv.writer(out, lineterminator="\n")
    writer.writerow(["keys", *tables])
    for key in source:
        writer.writerow([key, *(table[key] for table in tables.values())])
    CSV.write_bytes(out.getvalue().encode("utf-8"))
    listed = ", ".join(f'"res://i18n/strings.{lang}.translation"' for lang in tables)
    section = f"[internationalization]\n\nlocale/translations=PackedStringArray({listed})\n"
    project = PROJECT.read_text(encoding="utf-8")
    if "[internationalization]" in project:
        project = re.sub(r"\[internationalization\]\n\nlocale/translations=[^\n]*\n", lambda _: section, project)
    else:
        project = project.replace("[rendering]", section + "\n[rendering]")
    PROJECT.write_bytes(project.encode("utf-8"))
    print(f"i18n/strings.csv: {len(tables)} language(s), {len(source)} strings")
    return 0


if __name__ == "__main__":
    sys.exit(main())
