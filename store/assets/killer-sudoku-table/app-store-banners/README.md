# Killer Sudoku Table: App Store banners

Made on 2027-01-01 for version 1.2.0. No words, so both work in every language. Promotional art, not screenshots.

| File | Placement | Source |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | `source-header.png` |
| `search-1920x1280.png` | Search results | `source-search.png` |

Header: the last piece of cherry wood on its way into the table. Search: the whole table from above. Both show Expert board 41 of the game: every cage, total and number is where it is in the game.

Render: `games/killer-sudoku-table/dev/render_art.gd` (`header 3840 1646`, `search 3840 2560`). Export: `python3 tools/store_catalog/banner_export.py store/assets/killer-sudoku-table/app-store-banners`.

Checked: size, no alpha, focal point inside Apple's safe area (the search table reaches above and below it). Not checked: Preview in App Store Connect. Not uploaded.
