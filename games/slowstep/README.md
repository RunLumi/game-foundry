# Slowstep (MM-009)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Version 1.1.0. Walk slowly, or tap slowly: each step uncovers a part of an ink painting. Design and rules: [DESIGN.md](DESIGN.md). Store states: [publishing_status.json](publishing_status.json) and `store/release-status.csv`.

**Not validated:** demand, adults 40+, any real device, screen readers, native review of 74 languages.

## Run and test
```sh
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
bash ../../tools/run_game_tests.sh .                      # all tests, one after another, as CI does
python3 tools/i18n_build.py                               # check all languages and build i18n/strings.csv
python3 dev/store_pictures.py                             # store pictures from the real game (opens windows)
$G --path . --windowed --resolution 300x300 --script res://tools/shot.gd -- <folder> 414x896 2 walk20-13-20=maples
```

`dev/make_art.py` exports the paintings, `dev/make_sounds.py` the sounds, `tools/make_cjk_fonts.py` the Chinese fonts (again after every change of Chinese text).

## Safety
The help page says it: look where you go, put the phone away near traffic. The app has no sensors, asks for no permissions and never calls for attention.

## Credits
Zen Antique, Figtree, Fira Sans, Noto Sans SC and TC: SIL Open Font License 1.1, texts in `fonts/`. Paintings and icon: made for this game with image generation, see `store/assets/slowstep/concepts/PROMPTS.md`. Sounds: own work.
