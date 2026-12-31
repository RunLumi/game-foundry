# One Path: App Store banners

Made on 2027-01-01 for version 1.1.0. No words, so both work in every language. Promotional art, not screenshots.

| File | Placement | Source |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | `source-header.png` (header-a, made a little smaller by `make_header.py` so that the whole sailboat lies inside the safe area) |
| `search-1920x1280.png` | Search results | `source-search.png` (search-a, made smaller by `make_search.py`) |

Every sign is a real board of the game (Signs 3, 17 and 36: cat, sailboat, teapot): every tube, bend and joint is where it is in the game.

Prompts: `../concepts/PROMPTS.md` (Codex built-in image generation). Rebuild: `python3 tools/store_catalog/banner_export.py store/assets/one-path/app-store-banners`. Google Play header: `../v1/make_feature.py`.

Checked: size, no alpha, focal point in the middle. In the search banner the tip of the mast and the keel reach a little above and below Apple's safe area; what lies inside still reads as a sailboat. Not checked: Preview in App Store Connect.
