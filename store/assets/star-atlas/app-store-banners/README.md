# Star Atlas: App Store banners

Made on 2026-12-31 for version 1.1.0. No words, so both work in every language. Promotional art, not screenshots.

| File | Placement | Source |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | `source-header.png` (header-b, recomposed by `make_header.py` so that the crown lies inside the safe area) |
| `search-1920x1280.png` | Search results | `source-search.png` (search-a) |

Header: a queen's crown as a constellation over the painted board. Search: a real solved board of the game (Mixed, number 4), built in paper: every color and every crown is where it is in the game. header-a was dropped because it has two crowns on one color, which the rules forbid.

Prompts: `../concepts/PROMPTS.md` (Codex built-in image generation). Rebuild: `python3 tools/store_catalog/banner_export.py store/assets/star-atlas/app-store-banners`. Google Play header: `../v1/make_feature.py`.

Checked: size, no alpha, focal point inside Apple's safe area (the search board reaches above and below it; its middle rows read alone). Not checked: Preview in App Store Connect.
