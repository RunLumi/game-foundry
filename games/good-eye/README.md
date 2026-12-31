# Good Eye

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

**Status: live on the App Store and Google Play (1.0); 1.1.0 is this version. Demand and age fit are not validated.** See [experiment evidence](../../docs/research/global-45plus-top-three-games-2026-11-21.md), [design](DESIGN.md) and the [playtest protocol](../../docs/playtest.md).

## Play

1. Open `games/good-eye/project.godot` in **Godot 4.7.2 stable** and press **F5**.
2. Draw a line across the paper. A tap slides it, a handle turns it, the keys step it, Undo takes changes back.
3. Press **Cut**. Both pieces show their share; inside the target the next board opens and the slice you missed appears beside the true half.
4. The menu has the map of the 200 boards, **Daily five**, **Practice**, **Your eye**, settings and 75 languages. "?" explains every sign. Keyboard: arrows, Enter, Backspace (undo), Escape.

Progress is saved on the device (`user://good_eye_progress_v1.json`, the same file as before 1.1.0). A web build accepts `?seed=12345` and opens that shape in Practice.

Languages: edit `i18n/ui/<locale>.json`, then `python3 tools/i18n_build.py` (`--check` only validates) and, after Chinese changes, `tools/make_cjk_fonts.py`. All 74 translations are machine drafts, native review pending.

Captures: `tools/qa_shot.gd` with a mode from `scripts/qa.gd`, for example `pass23`, `de+map47`, `large+aim128`.

## Test

Run from the repository root:

```bash
godot --headless --path games/good-eye --editor --import --quit
godot --headless --path games/good-eye --script res://tests/test_geometry.gd
godot --headless --path games/good-eye --script res://tests/test_state.gd
godot --headless --path games/good-eye --script res://tests/test_scene.gd
godot --headless --path games/good-eye --script res://tests/test_levels.gd
```

Level data is generated, not hand-edited: `python3 tools/levelgen/good-eye.py` (from the repository root) rewrites `scripts/level_data.gd` deterministically.

The main CI also runs these tests. The [Good Eye Web Playtest workflow](../../.github/workflows/good-eye-preview.yml) verifies the matching official export templates, exports a single-threaded WebGL2 build and uploads a downloadable `good-eye-web-playtest` artifact. **It does not publish a website.** To serve the exported build locally, extract it and run `python3 -m http.server 8000 --bind 127.0.0.1` inside the folder; open `http://127.0.0.1:8000/` in a WebGL2-capable browser. Do not use `file://`.

**New artifacts contain `serve.py`:** Extract the entire ZIP, open a terminal in the same directory as `index.html`, run `python3 serve.py`, and visit `http://127.0.0.1:8000/`. Do not open the HTML file directly with `file://`. If loading fails, run `python3 serve.py --smoke` and follow [the browser NetworkError guide](../../docs/web-networkerror.md). Actions artifacts are downloads, not live websites.

## Correctness and limits

Each challenge uses an original seeded convex hull. The infinite line clips the polygon into two areas; score is `100 − 2 × abs(50 − percent_A)`. Percentages use actual clipped areas, not the shape's bounding box. Many cuts can be equally good; there is no unique solution.

**Level passability.** Every level is convex and original. `test_levels.gd` checks, with the game's own `split_geometry.gd`, that the best cut the buttons can reach is within the level's target. The reachable set is found by walking the controls, not assumed: Turn gives 18 angles from −90° to 80° in 10° steps, and Move gives 53 offsets from −0.26 to 0.26 (the 0.03 step clamps at the edges, so every 0.01 position is reached). That is 954 cuts per level. The generator checks the same search in Python and requires each level to beat its target by at least 0.05 points. The worst best-reachable error across all 200 levels is 0.23 points, and the tightest target is 1.5. Touch can place the line more finely than the buttons, but passability does not depend on that. The UTC date avoids different daily seeds across timezones. Local `user://` data may be lost through browser storage eviction or clearing.

The project is not validated for 45+ desirability, organic acquisition, retention, willingness to pay, physically tested mobile UI, signed native exports or store submission. Compare on real phones with an existing 50/50 game before adding a large generator, monetization or SDKs.
