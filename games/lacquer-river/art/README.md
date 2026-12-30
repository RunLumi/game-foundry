# Lacquer River art: where it came from

Generated on 2026-12-30 with the built-in image generation of the Codex CLI (`codex exec`, no API key, no personal data in the prompts). No other game or artist named, no outside reference picture. The prompts are in `store/assets/lacquer-river/concepts/PROMPTS.md`. Everything in the store pictures is the real game.

| File | Use | Attempts |
|---|---|---|
| `store/assets/lacquer-river/concepts/icon-v1.png` | app icon, Play icon | one |
| `store/assets/lacquer-river/concepts/header-v1.png` | Google Play header | one |

Order: `python3 tools/brand/brand_kit.py lacquer-river`, then `python3 games/lacquer-river/art/make_header.py` and `make_android_icon.py` (the brand kit overwrites their files), then `python3 tools/brand/store_shots.py lacquer-river`.
