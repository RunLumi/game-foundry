# Lemon Court art: where it came from

Generated on 2027-01-01 with the built-in image generation of the Codex CLI (`codex exec`, no API key, no personal data in the prompts). No other game, brand or artist named, no outside reference picture.

| File | Use |
|---|---|
| `pictures.json`, `gen.py` | the briefs of the stone table (day, evening) |
| `cut.py` | cuts the three faces out of the banner with the animals, and the joker's lemon out of the icon |
| `store/assets/lemon-court/concepts/concepts.json`, `gen.py` | icon, banner and header briefs |

Tiles, numbers, marks and everything else on the screen are drawn by code.

Order for the store files: `python3 tools/brand/brand_kit.py lemon-court`, then `make_header.py` and `make_android_icon.py` here (the brand kit overwrites their files), then `python3 tools/brand/store_shots.py lemon-court`.
