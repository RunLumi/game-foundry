"""Remove store localizations we do not support (Vietnamese: owner, 2026-12-31; AGENTS.md).

App Store: only the editable version and app info can change, and Apple copies the previous version's
localizations into a new one, so the upload tools call apple() on every update. Live and in-review
versions stay as they are. Google Play: listings are removed inside an edit.

Usage (credentials as in asc_client.py and play_client.py; lists only, unless --apply is given):
  python3 tools/store_catalog/unsupported_locales.py apple <app_id> [...] [--apply]
  python3 tools/store_catalog/unsupported_locales.py play <package> [...] [--apply]
"""
from __future__ import annotations

import sys

UNSUPPORTED = ("vi", "vi-VN")
EDITABLE = ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED")


def _apple_delete(asc, parent: str, kind: str, apply: bool) -> list[str]:
    found = [l for l in asc.get(f"{parent}/{kind}?limit=200")["data"] if l["attributes"]["locale"] in UNSUPPORTED]
    for loc in found if apply else []:
        asc.request("DELETE", f"/v1/{kind}/{loc['id']}")
    return [f"{kind}:{loc['attributes']['locale']}" for loc in found]


def apple(app_id: str, apply: bool = True) -> list[str]:
    import asc_client as asc
    done = []
    for ver in asc.get(f"/v1/apps/{app_id}/appStoreVersions")["data"]:
        if ver["attributes"]["appStoreState"] in EDITABLE:
            done += _apple_delete(asc, f"/v1/appStoreVersions/{ver['id']}", "appStoreVersionLocalizations", apply)
    for info in asc.get(f"/v1/apps/{app_id}/appInfos")["data"]:
        if info["attributes"].get("state") in EDITABLE:
            done += _apple_delete(asc, f"/v1/appInfos/{info['id']}", "appInfoLocalizations", apply)
    return done


def play_edit(edit_url: str, apply: bool = True) -> list[str]:
    """Remove unsupported listings inside an open edit; the caller commits."""
    import play_client as pc
    listings = pc.call("GET", f"{edit_url}/listings").get("listings", [])
    found = [l["language"] for l in listings if l["language"] in UNSUPPORTED]
    for language in found if apply else []:
        pc.call("DELETE", f"{edit_url}/listings/{language}")
    return found


def play(package: str, apply: bool = True) -> list[str]:
    import play_client as pc
    edits = f"{pc.BASE}/{package}/edits"
    edit = f"{edits}/{pc.call('POST', edits, {})['id']}"
    try:
        found = play_edit(edit, apply)
        if found and apply:
            pc.call("POST", f"{edit}:commit")
            return found
    except pc.PlayError:
        pc.call("DELETE", edit)
        raise
    pc.call("DELETE", edit)
    return found


def main(argv: list[str]) -> int:
    ids = [a for a in argv[1:] if a != "--apply"]
    if not ids or argv[0] not in ("apple", "play"):
        raise SystemExit(__doc__)
    apply, failed = "--apply" in argv, 0
    for id_ in ids:
        try:
            found = (apple if argv[0] == "apple" else play)(id_, apply)
            print(id_, "removed" if apply else "would remove", ", ".join(found) or "nothing", flush=True)
        except RuntimeError as err:  # AscError and PlayError
            failed += 1
            print(id_, "FAIL", str(err)[:400], flush=True)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
