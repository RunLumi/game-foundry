mode: new

# Game run 20261230-1204: Turncoat Shogi (IR-025, Shogi with a western piece option)

**Demand not validated. Age fit not validated.**

**Why NEW.** The last three game runs were improvements. Rule (b): Persimmon Go, Hopstitch, Millpond and Long Acre are ready at Apple and wait for one click by the owner (App Privacy, Publish). They were submitted again by API at 12:06; Apple answered `APP_DATA_USAGES_REQUIRED` for all four, so the click has not happened. Earlier runs were refused that click by the permission check, so it was not tried again. Persimmon Go also waits for Google's weekly limit (about 2027-01-02). Rule (a): the last CI runs on main were green; the open rejections (Cage Hearth, Kropki Pairs, Spades, Tangram Atelier, Word Ladder Lane) wait for decisions or sign-ins of the owner.

**Before it.** [RunLumi/game-foundry#692](https://github.com/RunLumi/game-foundry/pull/692) (store records) was read, 41 of 41 checks green, merged. [RunLumi/game-foundry#694](https://github.com/RunLumi/game-foundry/pull/694) was merged by its own session. [RunLumi/game-foundry#691](https://github.com/RunLumi/game-foundry/pull/691) has a live session and was left to it. The repository is at /Volumes/SANDISK-Data/runlumi/game-foundry, not at the path in the task; its main checkout holds uncommitted work and was not touched.

**Skills loaded.** gamedev:puzzle, gamedev:game-ui-ux.

## Screen (Apple US, English, 2026-12-30)
Eight queries through Apple's search API and 545 recent reviews of ten apps (US, GB, JP; first page per country), 230 of them with 1 to 3 stars. Table: `games/turncoat-shogi/DESIGN.md`.
- **Repeated in English:** no English although the listing promises it, so the pieces cannot be read (five apps); full-screen ads; an offline app that demanded an update without internet; "too small to read"; opponents far too strong.
- "shogi offline" returns Offline Shogi (0 ratings), Shogi (TM) (86), Shogi (539). Several new shogi apps came out in autumn 2026. Search volume, downloads, Google Play: unknown.
- **Compared with rivals: listings and reviews only, nothing installed or played.** We expect to lead on pieces a chess player can read, moves shown on the piece, check and checkmate explained on the board, a beatable first opponent, a 5x5 table with large squares, no ads. We trail on strength, online play, game records, ratings and any player evidence. First 30 seconds and nudges against a rival: not compared.
- **The name:** no app "Turncoat Shogi" among US results on 2026-12-30 (a "Turncoat Reversi" exists, by somebody else). No trademark register was searched.
- No idea was skipped: IR-025 was the first open row and overlaps no game of ours.

## What was built
Shogi as a tailor's table: camel and charcoal wool coats on blue flannel, moves stitched round the edge, a crimson lining when a piece is turned over, a taken piece changes coats and drops in your pocket. 9x9 and 5x5, four computer players, two people on one phone, head starts, 60 small knots, hints with a reason, picture, letter and Japanese faces, 37 languages, day and dusk, larger text, high contrast. First launch: checkmate in two taps.

**How built.** Haiku agents: rules, computer players, board art, screens, sheets. Sonnet agents: four for 36 game and 76 store languages, one for the review. The lead (Claude Opus 5.6): choice, brief, art direction, the C search for the knots, English text, fixes after captures and review, stores.

**Art.** Codex image generation; icon and header right the first time (`store/assets/turncoat-shogi/concepts/PROMPTS.md`).

**Fonts.** Vollkorn, Commissioner and Noto Sans SC/TC from /Volumes/SSD/fonts. Downloaded: Noto Serif JP, SIL OFL 1.1, from github.com/google/fonts `ofl/notoserifjp`, SHA-256 2fd527ba12b6a44ec30d796d633360da0aeba6c5d4af1304ce12bb4dc15a7dfc; cut to the 16 characters on the pieces.

## Found on the way
- **The moon on the silver disappeared on large squares:** its outline could not be cut into triangles at some sizes. Found in a capture, not by a test. `tests/test_piece_art.gd` now draws every piece at 61 sizes.
- **The first ladder of opponents was a cliff.** A simple test player lost to Mabel, then beat her 39 of 40, and never beat Arlo. Hugo was added and one share per player tuned: 35, 22 and 4 wins of 40 against Mabel, Hugo and Arlo, similar with other seeds.
- **A head start does not hand over the win:** without rook and bishop Arlo won 7 of 24 games against Hugo instead of 21; most others were undecided after 200 moves.
- **The first knot generator (Python) was too slow;** the C one gives thousands of candidates in seconds.
- **Independent review: 1 critical, 3 high, 2 medium, 3 low,** all fixed; `tests/test_regressions.gd`. The worst: with two players the second could not put a taken piece back; choosing Mabel in the menu on first launch did nothing; a drag let go outside the board still moved. The fixes were not reviewed again.
- **CI found what the local runs hid:** its tests share one save, so the shelf appeared with solved knots, and there the tick pushed the number out of its tile. Fixed; the language gate now always shows solved knots.
- In this shell (zsh) `$s` is not split into words; a probe hung for ten minutes because of it.

## Tests (Godot 4.7.2, headless, own HOME per file)
- 25 of 25 files pass. Rules 107,386 checks with the published move counts (9x9: 30, 900, 25,470; once by hand 719,731; 5x5: 14, 181, 2,512, 35,401; a test position: 207, 28,684). Languages 454,655 checks. Knots 3,027. UI sweep 3,000 taps.
- `tools/verify_problems.py`: 60 of 60 knots, separate code.
- Python tools: 351 tests; two need a local port and passed outside the sandbox. Store text: 0 problems in 5,051 files. `check_discovery.py` structure PASS; `--release` **fails**: demand not measured, no native review, public page review missing, the same gaps as the earlier new games.
- Captures looked at: 40 or so, at 375x600, 375x667, 414x896 and 768x1024, day and dusk, larger text, English, German, Russian, Japanese, Chinese, Arabic, Hebrew, Hindi, Finnish, French, Thai, and the store pictures.

## Not verified
Any phone, tablet or simulator; Android; VoiceOver and TalkBack; airplane mode on a device; how long Freya thinks on a phone (up to 1.55 s on an Apple M4); whether people beat Mabel; players of any age; the review prompt; native review of 36 game and 76 store languages (weakest by the translators' own account: Romansh, Zulu, Swahili, Amharic, Mongolian, Kyrgyz, Georgian, Armenian, Basque, Burmese, Odia, Lao). Store languages without game text say that the game appears in English. Reminder lines have not been read by a person and nothing is sent.
