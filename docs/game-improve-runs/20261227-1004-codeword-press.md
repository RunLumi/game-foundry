mode: improve

# Game improve run 20261227-1004: Codeword Press

**Why IMPROVE.** The last run was an improvement, so this one would have been NEW. Forcing rule (b) held again: Persimmon Go, Hopstitch, Millpond and Long Acre, built by earlier NEW runs, are not in both stores, and none can move without a sign-in to App Store Connect (the browser pane was signed out at 10:04).

**Why this game.** AGENTS.md puts the ranked queue first. Rank 5, Shut the Box, still has no host in a store. Rank 7, Daily Cryptograms (IR-046), uses the same move as Codeword Press: find the letter behind a number. The game is live in both stores and had only sixteen small grids; its last upgrade was on 2026-12-02. IR-046 and IR-254 (codewords without a word list) are marked `consolidate_into_codeword-press`.

**Before it.** No lock. One open pull request, [streamentry/game-foundry#632](https://github.com/streamentry/game-foundry/pull/632) (Four in a Row Table, from the daily ASO task), see "Other pull request". The task names /Volumes/SANDISK-Data/game-foundry; the repository is at /Volumes/SANDISK-Data/runlumi/game-foundry. The uncommitted work in the main checkout was left alone, so that checkout was not updated.

**Skills.** gamedev:puzzle and gamedev:game-ui-ux, both loaded.

## Ideas: 5 shipped, 0 dropped
Proposal: `games/codeword-press/docs/improvements/ideas-20261227-1004.md`. Version 1.1.0 (9).
1. **Cryptograms**, a second game with 100 original sayings.
2. **48 codewords without a word list**, 24 of 7x7 and 24 of 8x8, everyday words only.
3. **A play screen without instructions, and hints that teach:** the lamp shows the word, then the letter; "Why?" gives the reason; each key shows the number its letter stands on; "?" explains every mark.
4. **Fits every window** from 360x592 without scrolling; each game keeps its place; saves of 1.0.1 load; Android Back; privacy and support links; the system's review request.
5. **76 languages in the game (English only before) and a new shopfront:** name "Codeword Press: Cryptograms", header, eight pictures from the build, texts in 76 store languages, web page.

**How built.** The lead (Claude Opus 5.6): choice, design, rules, puzzle builder, page, sheets, all grids' words and sayings, English text, review of every diff. One Haiku agent: tests. Seven Sonnet agents: 75 languages in the game and the stores. One independent reviewer.

**Art.** One new picture (header), Codex image generation, `store/assets/codeword-press/SOURCES.md`. The icon is unchanged (a live icon changes only by the owner's decision).

**Fonts.** Nothing downloaded. Noto Sans SC/TC (SIL OFL) subsets cut from /Volumes/SSD/fonts/noto-cjk; source SHA-256 a3041811a78c361b1de50f953c805e0244951c21c5bd412f7232ef0d899af0da (SC), 864727d210d54f2537bbe23b3a839436c3992af72de9322af5270897246bd44f (TC).

## Found on the way
- **A proof is not a difficulty.** The solver that never guesses could finish nearly every puzzle from two given letters. For a person that is a hard start, so given letters now fall in steps: six to three in each size of grid, seven to three in the sayings. The steps are a judgment; no player has tried them.
- **Independent review: no high finding, 2 medium, 6 low.** All fixed except part of one: a full disk could wipe the save; undoing and retyping the last letter counted as another finished puzzle for the review request; opening the same puzzle again lost its undo steps; "Undo brings your letters back" was said when there was nothing to bring back; the review request could cover a sheet; the lamp's reason was not always true; a store sentence about given letters was not true of the first sixteen grids. Partly fixed: 8x8 squares are 40 px at 375x667 and about 33 px in a 360x592 window, below our 44 px rule; every square with the same number does the same job. The reviewer solved all 148 new puzzles with a search of its own: one answer each. The fixes were not reviewed again by a second reader.
- **By the gates:** the PRINTED stamp was wider than the screen in eleven or more languages with Larger text; a save with text in place of a switch raised a script error; keys fell under 44 px in the smallest window.
- **By eye:** key letters shrank after a language change or a display switch (new test: `test_display_switches`); capitals were cut off in sayings with Larger text; numbers and letters touched in the smallest squares.
- **In the drafts:** the sound and vibration lines taken from a card game said "hands" in Marathi, Tamil, Telugu and Kannada; replaced by Killer Sudoku's. TriPeaks, Hearts and Spades still have them.

## Tests (Godot 4.7.2, headless, a fresh HOME for each file)
- 22 of 22 files rc=0, no SCRIPT ERROR, Parse Error or FAIL line. New: `test_puzzles` (8,652 checks on the 148 new puzzles), `test_hints` (7,285; hints finish all 164), `test_games_keep` (101; a save of 1.0.1 and damaged ones), `test_fit` (67,060; six window sizes, Larger text), `test_display_switches` (520), `test_help_sheet` (23), `test_text_budget` (10), `test_back_button` (17), `test_release_config` (18), `test_apple_net`, `test_font_cover` (51), `test_locales` in four parts (about 953,000: 76 languages, 11 screens, two sizes, normal and larger text).
- **Existing checks changed** because the game did: choosing the next number is now by square, not by code; undo keeps 200 steps; the contrast, text size and 3,000-tap gates cover both games and all sheets. The tap gate and the fit gate leave out the confetti, which flies past the edge on purpose, and measure squares as they appear on the screen.
- 319 of 319 Python tests pass (outside the sandbox). Store text 0 problems in 4,974 files. `check_discovery.py` structure PASS; `--release` does not pass (the manifest is not reviewed: demand, native review and retention are not measured).
- Captures looked at: both games in play, hint, help, menu, list and printed at 360x592, 375x667, 414x896, 768x1024 and 1024x768; ten languages at 375x667; the eight store pictures and the header.

## Checklist rows moved
G3 and G8 (one answer, reasons for hints), G4 (undo, start over), G6, L2, L3, L5 (given letters in steps, everyday words, 48 different grids), L9 (own sayings), H1 (rules and marks behind "?"), P2 and S1 (each game keeps its place), A2 (bar, frame, outline and tick are shapes), U2, U3 and U5 (six window sizes, Back), X4 and Z4 (76 languages), O1 to O3 (pictures, header, text). H2, H3, X3 and X5 need people or a device and stay open.

## Compared with rivals (US App Store through iTunes search and customer reviews, 2026-12-27; nothing installed or played)
"codeword puzzle": 170 results, the first ten with 0 to 243,250 ratings, four of them under 300. "codewords": 161. "cryptogram": 183, the first ten with 782 to 243,250 ratings. "cryptogram offline": 181. "cryptograms no ads": 148. Ours in none of them; first for its own name. Of 538 recent reviews of seven rivals, 226 have 1 to 3 stars: for the leader, Cryptogram: Word Brain Puzzle, 55 of 81 name advertisements, for PlaySimple Cryptogram 58 of 85; one codeword app is criticised for "so many questionable words". We expect to lead on no interruptions, hints with reasons, everyday words, size of type and languages. We trail on 13x13 newspaper grids, number of puzzles, ratings and any player evidence. First 30 seconds against a rival: not compared.

## Not verified
Phones, tablets, simulators, Android, VoiceOver and TalkBack, airplane mode, players of any age, whether people find Cryptograms in the menu, whether the steps in difficulty feel fair, the review prompt, native review of 75 languages (unsure by the translators' own account: Romansh most of all; the local names of the two puzzles almost everywhere). Return nudges are not built. No backup or export of progress. The sayings are ours, but were not searched against published quotations.

## Merge
[streamentry/game-foundry#633](https://github.com/streamentry/game-foundry/pull/633), merged as d92bd14b5 with 59 of 59 checks green on the final head dc3143d4b, read before the merge. After the merge one job on main failed, Euchre Table's scene test, a game this pull request did not change; it deals from a random seed and passed when run again. Offered to the owner as a separate task.

## Other pull request
[streamentry/game-foundry#632](https://github.com/streamentry/game-foundry/pull/632) (Four in a Row Table) was open with one failing test when this run began. Its own session was still at work on it, with packages built, so this run left the branch alone. That session fixed and merged it.

## Store (2026-12-27)
- **Build:** signed 1.1.0 (9), IPA and AAB, from dc3143d4b; main holds the same game folder (tree a21a3f7c7). Read back from the packages: iPhone bundle ID, version, signature, privacy manifest (Coarse Location, Device ID, Product Interaction; no tracking); Android signature, permissions INTERNET and VIBRATE, no advertising ID. Not run on a phone.
- **Google Play: 1.1.0 (9) sent, not approved, not live.** Google's quick checks passed and Play Console says "now in review" (read at 13:22, UTC+7). 1.0.1 (8) stays live. One edit: full rollout, 87 listings, the new name, header, eight pictures, release notes in 87 languages. The console lists "Change app icon", but the file is the live icon. **Data safety changed** from "no data" (true for 1.0.1, false for this build) to approximate location, app interactions, device or other IDs: collected, not shared, optional, analytics, encrypted, no accounts, deleted within 90 days. The other declarations were not opened.
- **App Store: ready, not submitted.** Version 1.1.0 with build 9 VALID and attached; 50 locales with "What's New"; eight pictures in the 6.9 inch set; review notes; automatic release. **Blocked by a sign-in:** App Privacy has no API, and this is the first iPhone build of the game with usage statistics. The browser pane was signed out at 10:04 and at 12:43. 1.0.1 stays live.
- **Web page:** runlumi.app/games/codeword-press shows both games. A later push cancelled the check that starts the deployment; that check was run again and CI deployed the site, Worker version ab28de62-fa61-408e-9cb3-980acfba88f0, IndexNow 200 for 18 URLs.

## For the next run
1. **One sign-in to App Store Connect now frees twelve games.** App Privacy, then submit: Codeword Press, Four in a Row Table, TriPeaks Table, Dominoes Table, Chess Puzzles Table, Word Ladder Lane, Canasta Table, Pinochle Parlor; publish App Privacy and submit: Long Acre; create the records of Persimmon Go, Hopstitch and Millpond. Codeword Press: `STORE_VERSION=1.1.0 python3 tools/store_catalog/asc_submit.py $STORE_OUT/apple_apps.json codeword-press`.
2. **Thirteen iPhone games still have a newer VALID build that nobody submitted** (read by API today: Minesweeper Table 1.0.2, Cribbage Table 1.0.2, Thermometer Studio 1.1.0 and 1.0.2 of ten more). They are older than the usage statistics, so they may not need the sign-in. Not sent in this run: the commit and the tests behind each build must be checked first.
3. **Never rebuild or reorder the puzzle lists of Codeword Press:** saves name a puzzle by its place. Add at the end.
4. Other games whose key letters or buttons are dressed again after the start may lose Larger text the same way (`test_display_switches` shows how to check).
5. The queue: rank 5, Shut the Box, needs a host in the stores first; rank 9, Spider, and rank 12, Chicken Foot, have hosts; rank 11, Mini Crosswords, is next among the word games.
