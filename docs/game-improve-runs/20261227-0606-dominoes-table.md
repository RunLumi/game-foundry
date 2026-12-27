mode: improve

# Game improve run 20261227-0606: Dominoes Table

**Why IMPROVE.** The last run was an improvement, so this one would have been NEW. Forcing rule (b) held again: Persimmon Go, Hopstitch, Millpond and Long Acre, built by earlier NEW runs, are not in both stores, and none can move without a sign-in to App Store Connect (the browser pane was signed out at 06:05; Play Console was signed in). A fifth game would only have joined that queue.

**Why this game.** AGENTS.md puts the ranked queue first. Rank 1 was built in the last run; ranks 2 (Mexican Train, IR-229) and 3 (All Fives, IR-228) both belong inside Dominoes Table, second in the owner's download snapshot (11 in two weeks). Both ideas are marked `consolidate_into_dominoes-table`.

**Before it.** No open pull request, no lock, main green. The task names /Volumes/SANDISK-Data/game-foundry; the repository is at /Volumes/SANDISK-Data/runlumi/game-foundry. The uncommitted work in the main checkout was left alone, so that checkout was not updated. Read through the store APIs: 1.0.1 (2) is live on the App Store, 1.0.2 (3) on Google Play; the ledger still said "waiting".

**Skills.** gamedev:card-game and gamedev:game-ui-ux, both loaded.

## Ideas: 5 shipped, 0 dropped
Proposal: `games/dominoes-table/docs/improvements/ideas-20261227-0606.md`. Version 1.1.0 (4).
1. **All Fives.** Spinner, four arms, to 150. The table shows the sum of the open ends; tiles that score wear their points before you play; a switch turns that off.
2. **Mexican Train.** One row per train on one screen: flag or barrier, tiles held, the number to match. Two to four players, 5 or 10 rounds, double-nine. One key lays your hand out as your longest train. Every hand face up after the round.
3. **Four games, each keeps its place.** Changing the game used to throw the round away.
4. **Fits every window** from 360x592: text at its designed size (the page was laid out for 414x896 and shrunk, the fault the last run suspected in other games), Android Back, privacy policy and contact in the menu, the system's review request.
5. **A new shopfront:** header, eight pictures from the build, texts in 76 store languages, web page. `docs/discovery.json` claimed "three levels"; there are two; corrected.

**How built.** The lead (Claude Opus 5.6): choice, design, rules, computers, layouts, sheets, English text, review of every diff. One Haiku agent: six new test files. Nine Sonnet agents: 75 languages in the game and the stores. One independent reviewer.

**Art.** One new picture (header), Codex image generation, `store/assets/dominoes-table/SOURCES.md`. The icon is unchanged (a live icon changes only by the owner's decision).

**Fonts.** Nothing downloaded. Noto Sans SC/TC (SIL OFL) subsets cut again from /Volumes/SSD/fonts/noto-cjk (sources and SHA-256 as in the run log of 20261227-0205).

## Found on the way
- **Independent review: 1 high, 3 medium, 3 low, all fixed.** The high one: with the boneyard empty, a round was called blocked after everyone had passed once, although a pass opens a train and somebody could often play again (about a quarter to two fifths of blocked rounds). Also: a false hint sentence in All Fives, a stale "Wait for your turn", narrow tiles in long hands, undo across a change of game, the same deal in Draw and All Fives, two gaps in the help. Each rule fix has a check in the tests, except the stale line, the narrow tiles and undo across a change, which were only re-read. The fixes were not reviewed again by a second reader.
- **Found by the language gate:** the app crashed when the language was changed after a Mexican Train round had ended (a resize callback on the round-end sheet). It never reached a store. Long button texts pushed the menu off the screen in four languages, and the cross of an All Fives round could leave a very low panel. All fixed.
- **Rivals' complaints that shaped the design:** see the proposal. Nobody can see from a review whether a computer really cheats; our answer is that it is tested and that its draws are visible.

## Tests (Godot 4.7.2, headless, a fresh HOME for each file)
- 24 of 24 files rc=0, no SCRIPT ERROR, Parse Error or FAIL line. Largest: `test_fives` (923,458 checks: every position of 400 rounds counted a second time, points shown against points given, 7,776 layouts without overlap, 250 rounds of hints true of the table), `test_locales` in four parts (about 549,000: 76 languages, 11 screens, two sizes, normal and larger text), `test_train_rules` (38,865: legal plays against a second reading of the rules, 180 whole rounds, hidden tiles swapped, longest train against a full search), `test_hint_legal` (21,896), `test_fit` (4,524: six window sizes), `test_undo_stress` (4,206), `test_ui_sweep` (3,000 taps), `test_train_scene` (63), `test_games_keep` (52, with a save of 1.0.2).
- **By simulation:** three equal computers over 600 Mexican Train deals won 196, 200 and 198 rounds by seat. Sharp was left with 11.4 pips a round, Relaxed with 19.4. All Fives, 300 rounds: Sharp 10,780 points, Relaxed 8,780.
- **Existing checks changed** because the game did: `test_rules` plays whole rounds of Draw and Block only (All Fives has its own file); the contrast gate covers eight more screens; the language gate covers six more and runs in four parts.
- 318 of 318 Python tests pass (outside the sandbox, two start a local web server). Store text 0 problems in 4,974 files. `check_discovery.py` structure PASS; `--release` not run (demand, native review and retention are not measured). Not passed.
- Captures looked at: both new games in play, choosing, round end, help and menu at 375x667, 375x640, 360x592, 414x896, 430x932 and 768x1024, English only; the eight store pictures and the header. Other languages were checked by the gate, not by eye.

## Checklist rows moved
G1, G3, G8 (two rule sets with second readings, legal and true hints), G4 (undo in Mexican Train), G6 and L5 (two levels measured by simulation), H1 (rules and marks behind "?"), P2 (each game keeps its place), A2 (flag and barrier, not colour), U3 and U5 (six window sizes), X4 and Z4 (new text in 76 languages), O1 to O3 (pictures, header, text). H2, H3, X3 and X5 need people or a device and stay open.

## Compared with rivals (US App Store through the iTunes API and customer reviews, 2026-12-27; nothing installed or played)
"mexican train dominoes": 177 results, ours not among them; top ten from 0 to 21,717 ratings. "all fives dominoes": 177 results, ours not among them; up to 227,056 ratings. "dominoes offline": 187 results, ours not among them. We expect to lead on seeing every train, on visible draws and hands, on scoring you can follow, on no ads and on languages. We trail on the double-twelve set, playing with people, moving tiles by hand, ratings and any player evidence. First 30 seconds against a rival: not compared.

## Not verified
Phones, tablets, simulators, Android, VoiceOver and TalkBack, airplane mode, players of any age, whether players see every train they may use (the question of the queue), whether 5 rounds are the right length, the review prompt, native review of 75 languages (unsure by the translators' own account: the words for spinner, hub and barrier almost everywhere; the name All Fives). Return nudges are not built. No backup or export of progress.

## Merge
[streamentry/game-foundry#626](https://github.com/streamentry/game-foundry/pull/626), merged as 9fbf590b7 with 57 of 57 checks green on the final head, read before the merge.

## Store (2026-12-27)
- **Build:** signed 1.1.0 (4), IPA and AAB, from the game folder that main holds at 9fbf590b7 (same tree hash). Read back from the packages: iPhone bundle ID, version, signature, privacy manifest (Product Interaction, Coarse Location, Device ID; analytics; not linked; no tracking); Android signature, permissions INTERNET and VIBRATE, no advertising ID. Not run on a phone.
- **Google Play: 1.1.0 (4) sent at about 07:00 (UTC+7), not approved, not live.** Google's quick checks passed and Play Console says "now in review". 1.0.2 (3) stays live. Full rollout, 87 listings, new header, eight pictures, release notes in 87 languages. **Data safety changed** from "no data" (true for 1.0.2, false for this build) to approximate location, app interactions, device or other IDs: collected, not shared, optional, analytics, encrypted, no accounts, deleted within 90 days (as the privacy page says). The other declarations of 2026-12-18 were not opened again.
- **App Store: ready, not submitted.** Build 4 is VALID and attached to version 1.1.0; 50 locales with "What's New"; eight pictures in the 6.9 inch set (the old 6.5 inch pictures removed); review notes; automatic release. **Blocked by a sign-in:** App Privacy was declared "Data Not Collected", and this is the first iPhone build of the game with usage statistics. The browser pane was signed out at 06:05 and 06:55. 1.0.1 stays live. Build 3 (1.0.2), uploaded on 2026-12-18, was never submitted and is superseded.
- **Web page:** runlumi.app/games/dominoes-table shows the four games. Deployed by CI, Worker version 5d838cd4-6a4e-4058-bd4d-bb1c26ce3286, IndexNow 200 for 17 URLs.

## Also in this run: Canasta Table on Google Play
1.0.0 (1), whose computer can stop playing, was waiting in the first review. Its Data safety answers were read in Play Console and match the build with statistics, so 1.1.0 (2) was built from main and replaced it before anyone could install it (the public page answers 404). 87 listings, quick checks passed, in review; not approved, not live. The iPhone version still waits for the same sign-in.

## For the next run
1. **One sign-in to App Store Connect now frees ten games.** App Privacy, then submit: Dominoes Table, Chess Puzzles Table, Word Ladder Lane, TriPeaks Table, Canasta Table, Pinochle Parlor; publish App Privacy and submit: Long Acre; create the records of Persimmon Go, Hopstitch and Millpond. Dominoes Table: `STORE_VERSION=1.1.0 python3 tools/store_catalog/asc_submit.py $STORE_OUT/apple_apps.json dominoes-table`.
2. **Other live Android games may have the same false "no data" answer** once their next build carries statistics: read Data safety before every upload.
3. Other games with a 414x896 page probably also shrink their text on small phones (found in Chess Puzzles Table and here).
4. The queue: rank 5, Shut the Box, is next; rank 12, Chicken Foot, can reuse the Mexican Train table.
5. A tool trap: `codex exec` waits for ever on standard input when it runs in the background; close it with `< /dev/null`.
