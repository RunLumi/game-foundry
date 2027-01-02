# App Store banners

Made on 2027-01-02 on the Mac with Codex's built-in image generation; no personal data was sent. No words, so one file serves every language. Prompts and sources are in `src/`.

- `header-3840x1646.png`: the slate, king and queen of hearts, the ace and the sealed pack, by lamp light.
- `search-1920x1280.png`: the same table closer up. The first picture drew two hearts under each index letter; it was corrected with an image edit (`src/prompt-fix.txt`) before use.
- The art is an illustration of the game's objects, not a screenshot. Its court figures are not the drawings used in the game.

To export again: copy `src/header.png` and `src/search.png` to `source-header.png` and `source-search.png` here, then run `python3 tools/store_catalog/banner_export.py store/assets/chalk-sixty-six/app-store-banners`.
