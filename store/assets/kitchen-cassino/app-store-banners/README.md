# Kitchen Cassino: App Store banners

- `header-3840x1646.png`: product page header. A five and a three held by the clothes peg, beside the eight that will take them.
- `search-1920x1280.png`: search results image. The take written as a sum: 8 = 5 + 3.

Table backgrounds: Codex built-in `image_gen` (prompts and raw outputs in `src/`; no personal data sent).
Cards and peg: the game's own drawing code (`games/kitchen-cassino/art/render_banner_parts.gd`), so no card
is drawn by an image model. Rebuild with `python3 src/compose.py <parts dir>`.
