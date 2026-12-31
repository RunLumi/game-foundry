"""Upload App Store banners (creative assets) to an app's Asset Library and submit them on their own.

Standalone creative assets need no new app version. Three steps, so the result can be checked in between:
  python3 tools/store_catalog/asc_banners.py upload <app id> <image.png> [<image.png> ...]
  python3 tools/store_catalog/asc_banners.py status <app id>
  python3 tools/store_catalog/asc_banners.py submit <app id> <image id> [<image id> ...]
`submit` refuses images that are not PREPARE_FOR_SUBMISSION and never touches another review submission.
"""
from __future__ import annotations

import sys
import time
import urllib.request
from pathlib import Path

from PIL import Image

import asc_client as asc

IMAGES = "/v1/appAssetLibraryImages"
PROCESSING = ("AWAITING_UPLOAD", "UPLOAD_COMPLETE")


def library_id(app_id: str) -> str:
    return asc.get(f"/v1/apps/{app_id}/assetLibrary")["data"]["id"]


def library_images(app_id: str) -> list[dict]:
    path = f"/v1/appAssetLibraries/{library_id(app_id)}/images?filter[category]=CREATIVE_ASSETS&limit=50"
    return asc.get(path)["data"]


def check_file(png: Path) -> None:
    with Image.open(png) as im:
        if im.format != "PNG" or im.mode != "RGB" or "transparency" in im.info:
            raise SystemExit(f"{png}: needs to be a PNG without transparency, is {im.format} {im.mode}")


def upload(app_id: str, png: Path) -> dict:
    check_file(png)
    lib_id = library_id(app_id)
    existing = asc.get(f"/v1/appAssetLibraries/{lib_id}/images?filter[category]=CREATIVE_ASSETS&limit=50")["data"]
    if any(i["attributes"]["fileName"] == png.name for i in existing):
        raise SystemExit(f"{png.name} is already in the Asset Library; run status")
    data = png.read_bytes()
    made = asc.post("appAssetLibraryImages", IMAGES,
                    {"fileName": png.name, "fileSize": len(data), "category": "CREATIVE_ASSETS", "referenceName": png.stem},
                    {"assetLibrary": asc.rel("appAssetLibraries", lib_id)})["data"]
    for op in made["attributes"]["uploadOperations"]:
        chunk = data[op["offset"]:op["offset"] + op["length"]]
        headers = {h["name"]: h["value"] for h in op["requestHeaders"]}
        req = urllib.request.Request(op["url"], data=chunk, method=op["method"], headers=headers)
        with urllib.request.urlopen(req, timeout=120):
            pass
    asc.patch("appAssetLibraryImages", f"{IMAGES}/{made['id']}", made["id"], {"uploaded": True})
    return made


def wait_processed(image_id: str, tries: int = 10) -> dict:
    for _ in range(tries):
        image = asc.get(f"{IMAGES}/{image_id}")["data"]
        if image["attributes"]["state"] not in PROCESSING:
            break
        time.sleep(5)
    return image


def describe(image: dict) -> str:
    a = image["attributes"]
    size = a.get("imageAsset") or {}
    return f"{image['id']} {a['fileName']} {a['state']} {size.get('width')}x{size.get('height')} spec={a.get('specId')} {a.get('stateDetails') or ''}"


def submit(app_id: str, image_ids: list[str]) -> str:
    if not image_ids:
        raise SystemExit("submit requires at least one image id")
    if len(image_ids) != len(set(image_ids)):
        raise SystemExit(f"duplicate image ids passed to submit: {image_ids}")
    for image_id in image_ids:
        state = asc.get(f"{IMAGES}/{image_id}")["data"]["attributes"]["state"]
        if state != "PREPARE_FOR_SUBMISSION":
            raise SystemExit(f"{image_id} is {state}, not PREPARE_FOR_SUBMISSION")
    sub_id = asc.post("reviewSubmissions", "/v1/reviewSubmissions", {"platform": "IOS"},
                      {"app": asc.rel("apps", app_id)})["data"]["id"]
    for image_id in image_ids:
        asc.post("reviewSubmissionItems", "/v1/reviewSubmissionItems", {},
                 {"reviewSubmission": asc.rel("reviewSubmissions", sub_id),
                  "appAssetLibraryImage": asc.rel("appAssetLibraryImages", image_id)})
    done = asc.patch("reviewSubmissions", f"/v1/reviewSubmissions/{sub_id}", sub_id, {"submitted": True})
    return f"{sub_id} {done['data']['attributes']['state']}"


def main(argv: list[str]) -> None:
    if len(argv) < 2 or argv[0] not in ("upload", "status", "submit"):
        raise SystemExit(__doc__)
    command, app_id, rest = argv[0], argv[1], argv[2:]
    failed: list[str] = []
    if command == "upload":
        if not rest:
            raise SystemExit(__doc__)
        for made in [upload(app_id, Path(p)) for p in rest]:
            image = wait_processed(made["id"])
            print(describe(image))
            state = image["attributes"]["state"]
            if state != "PREPARE_FOR_SUBMISSION":
                failed.append(f"{image['id']} ({state})")
    elif command == "submit":
        if not rest:
            raise SystemExit(__doc__)
        print(submit(app_id, rest))
    for image in library_images(app_id):
        print("library:", describe(image))
    if failed:
        raise SystemExit(f"upload did not reach PREPARE_FOR_SUBMISSION: {', '.join(failed)}")


if __name__ == "__main__":
    main(sys.argv[1:])
