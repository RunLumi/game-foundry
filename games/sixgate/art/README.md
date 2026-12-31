# Sixgate art: where it came from

- **`icon.png`** is `store/assets/sixgate/concepts/icon-v1.png`: generated on 2026-12-31 with the built-in image generation of the Codex CLI from a flat layout that `art/make_icon.gd` draws with the game's own painters (the corner of a yard with its gate open, a pawn on its start square, a die showing six). One concept was made and accepted; no alternatives were compared. No personal data in the prompt, no other game or artist named. `icon_bg.png` is the same picture at 432 px and `icon_fg.png` is empty, as in Millpond, because Android launchers show the middle two thirds.
- **App Store banners:** `store/assets/sixgate/app-store-banners/` (README with prompts, sources, exports). The same script writes their layout guides.
- Everything in the screenshots is the real game (`tools/qa_shot.gd`).

Rebuild (windowed, from the repo root):
```bash
Godot --path games/sixgate --script res://art/make_icon.gd -- <out_dir>
# icon-1024.png is the layout guide, not the shipped icon
```
