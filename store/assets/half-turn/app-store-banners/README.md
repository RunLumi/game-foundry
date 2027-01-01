# App Store banners

Made on 2027-01-01 on the Mac with Codex's built-in image generation; no personal data was sent. No words, so one file serves every language.

- `header-3840x1646.png`: board 130 of the game (Maps 10, turned on its side), its S-shaped paper caught in the middle of its half turn. Source `src/header-c.png`.
- `search-1920x1280.png`: board 150 (Maps 30, turned on its side), a white thread through the pin joining two twin squares. Source `src/search-c.png`, cropped to `source-search.png` to lose a false border.
- `src/layout.py` draws both boards exactly from `data/boards.json` and checks that every paper is symmetric; its drawings were the reference the image model had to paint over. The first tries without a reference (`src/header-b.png`, `src/search-b.png`) had papers that were not symmetric round their pin, which would have been a false picture of the puzzle.
- Prompts are beside the pictures. To export again: copy `src/header-c.png` to `source-header.png`, then run `python3 tools/store_catalog/banner_export.py store/assets/half-turn/app-store-banners`.
