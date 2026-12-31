# Whimwood art: where it came from

Generated on 2026-12-31 with the built-in image generation of the Codex CLI (`codex exec`, no API key, no personal data in the prompts). No other game, brand or artist named, no outside reference picture.

| File | Use |
|---|---|
| `pictures.json` | the 24 briefs, the shared style, titles, last lines and figures |
| `gen.py` | paints them; `tools/make_gallery.py` crops them to 3:4 for the game |
| `store/assets/whimwood/concepts/concepts.json`, `gen.py` | icon, banner and header briefs |
| `draw_cut.py` | draws a cut over a picture, to look at it |

The figure pieces and everything else on the screen are drawn by code. Titles and last lines were written after looking at the finished paintings.

Order for the store files: `python3 tools/brand/brand_kit.py whimwood`, then `make_header.py` and `make_android_icon.py` here (the brand kit overwrites their files), then `python3 tools/brand/store_shots.py whimwood`.
