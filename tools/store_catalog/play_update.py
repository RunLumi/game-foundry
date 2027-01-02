"""Send an update of a live game to Google Play: store text and build in one edit.

The text of every language and the build change together, so the listing never describes
another build (for example "no data collection" next to a build that sends usage statistics).
Pictures and declarations are not touched: play_listing.py and play_data_safety.py do those.
Send the Data safety form first. The version comes from release_decisions in docs/store/en-US.json.

Usage: python3 tools/store_catalog/play_update.py <slug> [slug ...]
Env: GOOGLE_PLAY_SA, STORE_OUT (holds <slug>/<slug>.aab from build_all.sh).
"""
from __future__ import annotations

import os
import sys
import zipfile
from pathlib import Path

import play_client as play
from catalog import Game, select
from i18n_store import LOCALES, translations
from unsupported_locales import play_edit as remove_unsupported

LANG = "en-US"
NOTES_LIMIT = 500


def checked_bundle(game: Game, out: Path) -> Path:
    aab = out / game.slug / f"{game.slug}.aab"
    if not aab.exists():
        raise FileNotFoundError(f"missing {aab}")
    with zipfile.ZipFile(aab) as z:
        if not any(name.endswith("/telemetry.cfg") for name in z.namelist()):
            raise ValueError("the bundle has no telemetry config")
    return aab


def listings(game: Game) -> dict[str, dict]:
    meta = game.metadata()["google_play"]
    texts = {LANG: (meta["short_description"], meta["full_description"])}
    for lang, t in translations(game).items():
        for locale in LOCALES[lang]["play"]:
            texts.setdefault(locale, (t["short_description"], t["description"]))
    return {loc: {"language": loc, "title": meta["title"], "shortDescription": short, "fullDescription": full}
            for loc, (short, full) in texts.items()}


def live_code(base: str) -> int:
    releases = play.call("GET", f"{play.BASE}/{base}/tracks/production").get("releases", [])
    return max((int(c) for r in releases for c in r.get("versionCodes", [])), default=0)


def fill_edit(game: Game, base: str, aab: Path, version: str, code: int, notes: str) -> int:
    live = live_code(base)
    if code <= live:
        raise ValueError(f"version code {code} is not newer than {live} in production")
    texts = listings(game)
    for locale, body in texts.items():
        play.call("PUT", f"{play.BASE}/{base}/listings/{locale}", body)
    remove_unsupported(f"{play.BASE}/{base}")
    sent = play.call("POST", f"{play.UPLOAD}/{base}/bundles?uploadType=media", raw=aab.read_bytes(),
                     content_type="application/octet-stream")
    if sent["versionCode"] != code:
        raise ValueError(f"the bundle has version code {sent['versionCode']}, expected {code}")
    release = {"name": version, "versionCodes": [str(code)], "status": "completed",
               "releaseNotes": [{"language": LANG, "text": notes}]}
    play.call("PUT", f"{play.BASE}/{base}/tracks/production", {"track": "production", "releases": [release]})
    return len(texts)


def update(game: Game, out: Path) -> str:
    aab = checked_bundle(game, out)
    meta = game.metadata()
    version, code = meta["release_decisions"]["version_name"], int(meta["release_decisions"]["version_code"])
    notes = meta["google_play"].get("release_notes") or meta["apple"]["release_notes"]
    if len(notes) > NOTES_LIMIT:
        raise ValueError(f"release notes have {len(notes)} characters, Play allows {NOTES_LIMIT}")
    edits = f"{play.BASE}/{game.app_id}/edits"
    edit = play.call("POST", edits, {})["id"]
    try:
        count = fill_edit(game, f"{game.app_id}/edits/{edit}", aab, version, code, notes)
        play.call("POST", f"{edits}/{edit}:commit")
    except Exception:
        try:
            play.call("DELETE", f"{edits}/{edit}")
        except play.PlayError as err:
            print(f"warning: {game.slug}: failed to delete Play edit {edit}: {err}", file=sys.stderr)
        raise
    return f"{version} ({code}) sent to production with {count} listings"


def main(argv: list[str]) -> int:
    if not argv:
        raise SystemExit(__doc__)
    if "evergrove" in argv:
        raise SystemExit("Mosselora is not a catalog game: each release needs the owner's approval")
    out = Path(os.environ["STORE_OUT"])
    failed = 0
    for game in select(argv):
        try:
            print(game.slug, update(game, out), flush=True)
        except (play.PlayError, FileNotFoundError, ValueError) as err:
            failed += 1
            print(game.slug, "FAIL", str(err)[:500], flush=True)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
