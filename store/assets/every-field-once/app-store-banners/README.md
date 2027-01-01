# App Store banners

Made on 2027-01-02 on the Mac with Codex's built-in image generation; no personal data was sent. No words, so one file serves every language.

The field map in both is the real map Mill Bottom 11 with its one road (`src/ref-board.png`, a capture of the game): same fields, same crops, same hedges, same turns. It was compared with the capture by eye, field by field.

- `header-3840x1646.png`: the parish at sunrise with three of the game's landmarks. Source `src/header-c.png`, enlarged twice; prompt beside it.
- `search-1920x1280.png`: the same map from straight above, small enough for Apple's safe area. Source `src/search-c.png`; prompt beside it.
- Used as references for these: `src/search-a.png`, `src/header-a.png`.
- Not used: `src/search-b.png` (the lane has a dead end, which the rules forbid), `src/header-b.png` (the road runs round the fields, not through them), `src/header-a.png` (invented fields).

To export again: copy the two sources to `source-header.png` and `source-search.png`, then run `python3 tools/store_catalog/banner_export.py store/assets/every-field-once/app-store-banners`.
