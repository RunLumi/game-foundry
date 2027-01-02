mode: improve

# Run 20270102-1100: Goodnight Row, first Google Play release

**Why this game:** the owner asked for its release by name. PR 817 was already merged and 1.0.0 (1) already in App Review (submitted 00:50), so the work left was Google Play.

**Demand not validated. Age fit not validated. Nobody in the audience has played it.**

## Found and fixed before sending (PR 842)
- **Round launcher icon cropped.** `tools/brand/brand_kit.py` had written the whole picture over `icon_bg.png` and an empty `icon_fg.png`. The window is now its own layer inside the visible area and the gable is drawn smaller behind it (`art/pictures.gd`, `-- layers`). `apply_to_game: false` keeps it that way. `icon.png` is unchanged, so App Review is not affected.
- **Themed icon was Godot's robot.** `icon_mono.png` shows the window with its pot.
- **Back left the game from an open page.** Android 16 reports a Back *key* twice within one frame: the first closed the page, the second quit. A swipe and the button on the screen report once (tested). Two in one frame now count once. About 50 other games handle Back the same way and were not changed.
- Tests for all three failed first.

## Checks
- Local on `c4241a973`: 18 of 18 game test files, 476 tool tests, kit, telemetry, release audit. CI 8 of 8.
- Android emulator (Android 16, 1080x2400, airplane mode, APK of the same folder without statistics settings): first house done, next house, hint, the street, progress kept after a forced stop, Back. No script error.
- Bundle read: signature, statistics settings, no advertising ID permission, three icon layers, SHA-256 `aea5535dd68a90f1d621ecce3d114cdfa787a38968a8671774076cee6ff16bc9`.

## Google Play
- App 4973638634739072516 created 2027-01-02 (the weekly limit did not stop it), free, game, Google's automatic protection left on (the default).
- Listing and bundle through the API; 45 listings read back, none missing or different.
- Answers: no ads, nothing restricted, no advertising ID, not a government app, no financial or health features, trader yes with the runlumi.app terms, target age 18 and over, Data safety as in `docs/TELEMETRY.md`, category Puzzle, 178 countries and regions. Content rating: Game, 14 times No; lowest age ratings.
- Google's pre-checks: no problem. Two warnings about missing crash symbol files.
- Sent at 13:01 (UTC+7), 57 changes, read back "Your changes are now in review". **Not approved, not live.**

## Not checked
A real phone or tablet, the signed bundle itself running, TalkBack, sound and haptics, players, native review of 35 languages.

## Next
Read both stores' answers. After a 4.3(a) rejection at Apple stop and tell the owner.
