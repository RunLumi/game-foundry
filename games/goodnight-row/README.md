# Goodnight Row

Lights out on the fronts of houses: press a window and it switches, and so do the windows directly above, below and beside it, until every shutter is closed. Store name **Goodnight Row: Lights Out**, `com.streamentry.goodnightrow`. Idea IR-574. Design, rules and limits: [DESIGN.md](DESIGN.md).

1.0.0 (1). Submitted to the App Store on 2027-01-02, waiting for review; sent to Google Play the same day, in review. Store state: `publishing_status.json`. Age fit not validated; demand not validated; nobody in the audience has played it.

## What it is
- 180 houses in six streets of thirty, from 3 by 3 to 6 by 7 windows. A front can have a gable, a tower, steps, a door or a bricked-up window, so a press has fewer neighbours there.
- A house is done when every window is dark. Every house can be done: each start was made by pressing windows of a dark house.
- The fewest presses are worked out exactly for every house and stand beside the player's own count. A house done in the fewest presses gets a moon.
- A flower pot stands on every window pressed an odd number of times.
- A hint frames a window of a shortest way and says how many presses are still needed; asked again, it presses the window, and the house then counts as done with help. When a shortest way takes one of the player's presses back, the hint points at that window, and pressing it then takes the press and its count back.
- Undo, start again (which can be undone); every house stays as it was left. All houses are open from the start.
- The list of houses is the street itself: thirty houses side by side, every window as it was left. Each street is built its own way (`scripts/facade.gd`).
- No clock, no coins, no ads.
- Larger text, high contrast, reduce motion, early evening and midnight, backup as text. 36 languages in the game; all but English are machine drafts, native review pending.

## Run and test
```bash
Godot --path games/goodnight-row                      # Godot 4.7.2
tools/run_game_tests.sh games/goodnight-row           # all tests, one after another, as in CI
python3 games/goodnight-row/tools/make_houses.py      # run from games/goodnight-row: makes data/houses.json again, the same houses
python3 games/goodnight-row/tools/make_houses.py --check   # fails if data/houses.json would change
python3 games/goodnight-row/tools/i18n_build.py       # checks and builds the language table
Godot --path games/goodnight-row --script res://art/pictures.gd   # paints the icon (windowed, not headless)
```
On the Windows PC: `bash .ssd/launch-tools/wintests.sh games/goodnight-row` (Godot keeps `user://` under `APPDATA` there).

## Making the content
Everything on the screen is drawn by code (`scripts/facade.gd`, `scripts/house_view.gd`, `scripts/house_thumb.gd`, `scripts/sky.gd`, `scripts/help_art.gd`); the icon by `art/pictures.gd` with the same colours and window. No picture in the game was generated; the two App Store banners were (Codex, `store/assets/goodnight-row/app-store-banners/`). Houses: `tools/make_houses.py` (fixed seed). Chinese fonts: `tools/make_cjk_fonts.py` (SIL OFL, licences in `fonts/`). Sounds: CC0, `assets/sfx/CREDITS.txt`.

## Status
- Players: nobody has played it. How hard the later streets feel: unknown.
- Real phone or tablet, iOS simulator: not run on any. Android: an APK of the same game folder without the statistics settings was played on an emulator (Android 16, airplane mode) on 2027-01-02; the signed packages themselves have not been run.
- App Store: Apple ID 6855176633, waiting for review. Google Play: app 4973638634739072516, 1.0.0 (1) in review.
- Return reminders: written, not shipped (no native bridge in this build).
- Search volume for "lights out puzzle": unknown.
