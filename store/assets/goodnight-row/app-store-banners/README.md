# App Store banners

Made on 2027-01-02 on the Mac with Codex's built-in image generation; no personal data was sent. No words, so one file serves every language. Two captures of the real game (`src/ref-*.png`) were the reference for houses, windows and colours.

- `header-3840x1646.png`: early evening, five houses awake and one asleep with the moon over it. Source `src/header-b.png` in Apple's own size, not enlarged; prompt beside it.
- `search-1920x1280.png`: what one press does: the window with the flower pot and the four round it. Source `src/search-a.png`, prompt beside it.
- Not used: `src/header-a.png` (a street asleep, one house still lit: as dark as the search picture and enlarged twice); `src/search-b.png` (the moon shows twice behind one roof, and a window sill hangs without a window).

To export the search picture again: copy both sources to `source-header.png` and `source-search.png`, run `python3 tools/store_catalog/banner_export.py store/assets/goodnight-row/app-store-banners`, then copy `src/header-b.png` over the header.
