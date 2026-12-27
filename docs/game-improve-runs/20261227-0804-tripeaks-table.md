mode: improve

# Game improve run 20261227-0804: TriPeaks Table

**Why IMPROVE.** The last run was an improvement, so this one would have been NEW. Forcing rule (b) held again: Persimmon Go, Hopstitch, Millpond and Long Acre, built by earlier NEW runs, are not in both stores, and none can move without a sign-in to App Store Connect (the browser pane was signed out at 08:05; Play Console was signed in).

**Why this game.** AGENTS.md puts the ranked queue first. Rank 5, Shut the Box, is meant as a mode of Box Forecast, which is in no store and has no store build settings: it would have joined the queue for the sign-in. Rank 6, Golf Solitaire (IR-129), uses the same move as TriPeaks, one rank up or down, and TriPeaks Table already waits for that sign-in, so the update adds nothing to the queue. The queue compared Golf with FreeCell; the shared move decided for TriPeaks. IR-129 is marked `consolidate_into_tripeaks-table`.

**Before it.** No open pull request, no lock, main green. The task names /Volumes/SANDISK-Data/game-foundry; the repository is at /Volumes/SANDISK-Data/runlumi/game-foundry. The uncommitted work in the main checkout was left alone, so that checkout was not updated. App Store Connect was read by API for 78 games: no new rejection. Rejected and waiting for the owner: Cage Hearth, Kropki Pairs, Spades Table.

**Skills.** gamedev:card-game and gamedev:game-ui-ux, both loaded.

## Ideas: 5 shipped, 0 dropped
Proposal: `games/tripeaks-table/docs/improvements/ideas-20261227-0804.md`. Version 1.2.0 (3).
1. **Golf Solitaire, only deals that can be won, from easy to hard.** Seven columns of five open cards, no jokers, Ace and King not neighbours. The same hints, undo, daily deal and "Go back N moves" as TriPeaks.
2. **The two ranks that fit, beside the pile**, each with an arrow. An Ace or a King shows one.
3. **Two games, each keeps its place:** table, undo, record, daily deals. Saves of 1.0.0 and 1.1.0 load.
4. **Fits every window** from 360x592 with text at its designed size; Android Back closes the open sheet.
5. **76 languages in the game (39 before) and a new shopfront:** header, eight pictures from the build, texts in 76 store languages, web page. The web page still said that some deals cannot be won; corrected.

**How built.** The lead (Claude Opus 5.6): choice, design, rules, solver, table, sheets, English text, review of every diff. One Haiku agent: six new test files. Seven Sonnet agents: 75 languages in the game and the stores. One independent reviewer.

**Art.** One new picture (header), Codex image generation, `store/assets/tripeaks-table/SOURCES.md`. The icon is unchanged (a live icon changes only by the owner's decision).

**Fonts.** Nothing downloaded. Noto Sans SC/TC (SIL OFL) subsets cut again from /Volumes/SSD/fonts/noto-cjk; source SHA-256 a3041811a78c361b1de50f953c805e0244951c21c5bd412f7232ef0d899af0da (SC), 864727d210d54f2537bbe23b3a839436c3992af72de9322af5270897246bd44f (TC).

## Found on the way
- **"Can be won" is not "fair".** The first version dealt winnable shuffles in random order. A simple simulated player lost 95% of them, and "Go back" returned a median of 35 moves, nearly to the start. Now the 6,500 most forgiving of 18,224 winnable layouts are ordered from easy to hard: the same player clears 64 of the first 100, 29 of deals 501 to 600, 6 of 2,501 to 2,600 and none of the last 100. TriPeaks deals are still in random order.
- **The solver** needed up to 1.5 million positions to prove a loss. Counting the cards that can still be landed on cut the work eleven times, with the same answers. Longest search back on a Mac: about 0.35 s in all, in slices of a few milliseconds. On a phone: unknown.
- **Independent review: no high or medium finding, 2 low, both fixed:** an Ace on a King was refused in Golf with "one higher or lower", which a TriPeaks player reads as wrong; and a comment gave a wrong reason for a right shortcut. The reviewer compared 459 positions with a solver of its own, without mismatches. The ordering of the deals came after this review and was checked by tests and simulation only.
- **By the gates and by eye:** the tick on the chosen game was a letter that the bundled fonts lack (now drawn); in Burmese the "?" button was stretched; one store picture showed an Ace under "See the two ranks that fit".
- **In the drafts:** Lithuanian, Bengali and Thai had suits mixed up, Serbian mixed two alphabets, Sinhala called a deal "a win", Italian called the pile the stock. Fixed here; sibling games that lent these words (Hearts, Spades, Dominoes) may have the same faults.

## Tests (Godot 4.7.2, headless, a fresh HOME for each file)
- 25 of 25 files rc=0, no SCRIPT ERROR, Parse Error or FAIL line. New: `test_golf_rules` (37 checks; every position of 300 random games against a second reading of the rules), `test_golf_deals` (16; 100 deals won by replaying the line, 25 losing shuffles stay out, solver against a plain search, difficulty rises), `test_golf_scene` (32), `test_games_keep` (62; also a save of 1.1.0 and seven damaged ones), `test_fit` (13,222; six window sizes, Larger text), `test_back_button` (11). `test_locales` in four parts: about 307,500 checks, 76 languages, 11 screens, two sizes, normal and larger text.
- **Existing checks changed** because the game did: contrast, text size, text budget, bundled fonts and the 3,000 taps now cover Golf; the language gate covers three more screens and expects 76 languages.
- 318 of 318 Python tests pass (outside the sandbox). Store text 0 problems in 4,974 files. `check_discovery.py` structure PASS; `--release` not run (demand, native review and retention are not measured). Not passed.
- Captures looked at: Golf at the start, in play, stuck, won, help and menu at 360x592, 375x667, 414x896 and 768x1024; ten languages at 375x667; the eight store pictures and the header.

## Checklist rows moved
G1, G3, G8, L2 (Golf rules restated in the tests, every deal proven, hints true), G6 and L5 (Golf deals ordered by a simulated casual player), H1 (rules and marks behind "?"), P2 and S1 (each game keeps its place), A2 (arrows, flag and tick are shapes), U2, U3 and U5 (six window sizes, Back), X4 and Z4 (76 languages), O1 to O3 (pictures, header, text). H2, H3, X3 and X5 need people or a device and stay open.

## Compared with rivals (US App Store through iTunes search and customer reviews, 2026-12-27; nothing installed or played)
"tripeaks offline": 171 results, ours #2. "golf solitaire": 190 results, five of the first ten with fewer than 1,000 ratings, the first with 153,111; ours not among them. "golf solitaire offline": 189 results, the first ten are general solitaire apps. "golf solitaire no ads": 183 results. Of 177 recent reviews of five Golf apps, 48 have 1 to 3 stars: an advertisement after every round, freezes that end in a new download, deals that cannot be won or feel rigged, one "Too small". We expect to lead on winnable deals, the way back, no ads, plain rules and languages. We trail on nine-hole rounds and courses, ratings and any player evidence. First 30 seconds against a rival: not compared.

## Not verified
Phones, tablets, simulators, Android, VoiceOver and TalkBack, airplane mode, players of any age, whether the two ranks beside the pile help (the question of the queue), whether players find Golf in the menu, whether the simulated casual player is like a person, the review prompt, native review of 75 languages (unsure by the translators' own account: Romansh most of all; "front card", "flag" and the name of Golf in several). Return nudges are not built. No backup or export of progress. Real playing cards (founder, 2026-12-20): the shared deck does not exist.

## Merge
[streamentry/game-foundry#629](https://github.com/streamentry/game-foundry/pull/629), merged as f81a4b034 with 38 of 38 checks green on the final head, read before the merge.

## Store (2026-12-27)
- **Build:** signed 1.2.0 (3), IPA and AAB, from 4f9e03aa9; main holds the same game folder (tree 8206cf2a3). Read back from the packages: iPhone bundle ID, version, signature, privacy manifest (Coarse Location, Device ID, Product Interaction; no tracking); Android signature, permissions INTERNET and VIBRATE, no advertising ID. Not run on a phone.
- **Google Play: 1.2.0 (3) sent, not approved, not live. Google's quick checks passed and Play Console says "now in review" (read at 09:05, UTC+7).** 1.1.0 (2), sent on 2026-12-26, was approved and stays live meanwhile. One edit: full rollout, 87 listings, new header, eight pictures, release notes in 87 languages. The console lists "Change app icon", but the file is the live icon, pixel for pixel. Data safety was corrected with 1.1.0 and still matches; the console asks for no declaration.
- **App Store: ready, not submitted.** Version 1.1.0, never submitted, became 1.2.0; build 3 is VALID and attached; 50 locales with "What's New"; eight pictures in the 6.9 inch set; review notes that say where Golf is; automatic release. **Blocked by a sign-in:** App Privacy says "Data Not Collected", which is false for this build. The browser pane was signed out at 08:05 and at 08:52. 1.0.0 stays live.
- **Web page:** runlumi.app/games/tripeaks-table shows both games. Deployed by CI, Worker version f9f12720-7986-4821-8b82-1cc7025b395f, IndexNow 200 for 17 URLs.

## For the next run
1. **Thirteen iPhone games may be able to move without the sign-in.** Each has a newer build that was uploaded between 2026-12-04 and 2026-12-18, waited for an older version, and was forgotten once that was approved: Minesweeper Table 1.0.2 (3), Cribbage Table 1.0.2 (9), Thermometer Studio 1.1.0 (9), and 1.0.2 (9) of Numberlink Paths, One Path, Pipe Garden, Quiet Camp, Renzoku Meadow, Ripple Rooms, Sliding Tiles, Star Atlas, Vowel Garden and Word Square Studio. Found in the ledger, with the live versions read by API; the builds themselves were not opened. They are older than the usage statistics (2026-12-19), so "Data Not Collected" should be true for them: check that in each package first.
2. **One sign-in to App Store Connect still frees ten games.** App Privacy, then submit: TriPeaks Table, Dominoes Table, Chess Puzzles Table, Word Ladder Lane, Canasta Table, Pinochle Parlor; publish App Privacy and submit: Long Acre; create the records of Persimmon Go, Hopstitch and Millpond. TriPeaks Table: `STORE_VERSION=1.2.0 python3 tools/store_catalog/asc_submit.py $STORE_OUT/apple_apps.json tripeaks-table`.
3. **Order the TriPeaks deals from easy to hard as well**, with the same simulated player; and look at the other games that deal "only winnable" (FreeCell, Pyramid).
4. The queue: rank 5, Shut the Box, needs a host in the stores first; rank 7, Daily Cryptograms, is next; rank 9, Spider, and rank 12, Chicken Foot, have hosts.
5. Suits in Lithuanian, Bengali and Thai: check the sibling card games.
6. Google removed Gin Rummy Table on 2026-12-23; the appeal is still open (read in Play Console at 08:20).
