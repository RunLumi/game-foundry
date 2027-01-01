# Pumpkin Cellar: App Store banners

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | 3840 x 1646 |
| `search-3840x2560.png` | Search results | 3840 x 2560 |

Header: evening, the last pumpkin on its way to the lit hole. Search: the whole game at a glance, badger, pumpkin, hole, in one row. No words, so both files work in every language. Promotional art, not screenshots.

**Not made with the Codex `imagegen` skill:** on 2027-01-01 at 11:10 it answered "Your workspace is out of credits". Both are painted by the game's own renderer, from the same badger and pumpkin that are in the game: `games/pumpkin-cellar/art/paint.cpp`, scenes `header` and `search` in `art/scenes.h`. Each scene was rearranged three times after looking at it. Again: `python3 games/pumpkin-cellar/art/paint.py scene header 3840 1646 out.png 2`.
