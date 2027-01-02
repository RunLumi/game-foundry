# Farkle Table: store banners (1.1.0, 2027-01-02)

Rendered in Godot from the game's own 3D dice and its own score sheet (`games/farkle-table/tools/render_art.gd`, `dice_model.gd`). No image model, no outside art, no words besides what stands on the sheet.

| File | Use |
| --- | --- |
| `header-3840x1646.png` | product page header |
| `search-3840x2560.png` | search results |
| `../v1/play-feature-1024x500.png` | Google Play header |

`Godot --rendering-method forward_plus --path games/farkle-table --script res://tools/render_art.gd -- search <out.png> 3840 2560`
