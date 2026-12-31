# Puffin Pier art: where it came from

Generated on 2026-12-31 with the built-in image generation of the Codex CLI (`codex exec`, no API key, no personal data in the prompts). No other game or artist named, no outside reference picture. The prompts are in `store/assets/puffin-pier/concepts/PROMPTS.md`. Everything in the store pictures is the real game; its birds, table and pier are drawn by code (`scripts/bird.gd`, `table_view.gd`, `crowd.gd`).

| File | Use |
|---|---|
| `store/assets/puffin-pier/concepts/icon-a.png` | app icon, Play icon (of two directions) |
| `store/assets/puffin-pier/concepts/play-a.png` | Google Play header |
| `store/assets/puffin-pier/app-store-banners/` | App Store banners |

Order: `python3 tools/brand/brand_kit.py puffin-pier`, then `python3 games/puffin-pier/art/make_header.py` and `make_android_icon.py` (the brand kit overwrites their files), then `python3 tools/brand/store_shots.py puffin-pier`.
