# Akari Evening: App Store banners

Made on 2026-12-31 for version 1.1.0. No words, so both work in every language. Promotional art, not screenshots.

| File | Placement | Source |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | `source-header.png` (header-b) |
| `search-1920x1280.png` | Search results | `source-search.png` (search-b) |

Header: the lane at street height, houses with their windows on, lamps between them. Search: a real solved board of the game (number 23), built as a miniature: every lamp, house and lit square stands where it stands in the game, so nobody who knows the puzzle finds two lamps that shine on each other. The first search picture had that mistake.

Prompts: `../concepts/PROMPTS.md` (Codex built-in image generation). Rebuild: `python3 tools/store_catalog/banner_export.py store/assets/akari-evening/app-store-banners`. Google Play header: `../v1/make_feature.py`.

Checked: size, no alpha, Apple's safe area (the search board reaches above and below it; the rows inside it read alone). Not checked: Preview in App Store Connect.
