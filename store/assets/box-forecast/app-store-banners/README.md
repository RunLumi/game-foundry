# Box Forecast: App Store banners

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | 3840 x 1646 |
| `search-3840x2560.png` | Search results | 3840 x 2560 |

One painting from storm to sun, with the red box on the pier between them: the idea of the game without a word, so both files work in every language. Header: only the 9 still stands. Search: a box in play, 4 and 5 chosen for a roll of 9. Promotional art, not screenshots.

**Not made with the Codex `imagegen` skill:** on 2027-01-01 at 13:27 it answered "Your workspace is out of credits". Both are rendered from the same enamel plates, dice and sky shader that are in the game: `games/box-forecast/dev/scenes.gd`. Each scene was rearranged four to five times after looking at it. Again: `Godot --rendering-method forward_plus --path games/box-forecast --script res://dev/render_art.gd -- header out.png 3840 1646`.
