mode: improve

# Game improve run 20261229-2206: Cribbage Table

**Why IMPROVE.** The last run was an improvement, so this one would have been NEW. Forcing rule (b) held: Persimmon Go, Hopstitch and Millpond have no App Store record and Long Acre is not submitted, and none can move while App Store Connect is signed out (browser pane, read at 22:04, UTC+7). Rule (a) pointed at this game: it is one of the live card games whose iPhone version was built before suits were drawn as shapes.

**Before it.** The lock was two days old and was replaced. One open pull request, [RunLumi/game-foundry#651](https://github.com/RunLumi/game-foundry/pull/651) (records of Spades Table), had one failed check: the job reached its 15 minute limit with no failing test. The QA replay redrew the table for every card; it now draws once, the job limit is 25 minutes, and that job took 7 min 47 s. Merged as d1c414737 with 38 of 38 checks green. The task names /Volumes/SANDISK-Data/game-foundry; the repository is at /Volumes/SANDISK-Data/runlumi/game-foundry. Its main checkout holds uncommitted work and was not updated. A first command of this run changed one line of a workflow file there by mistake; it was put back at once and compared.

**Skills loaded.** gamedev:card-game, gamedev:game-ui-ux.

## Ideas: 5 shipped, 0 dropped
Proposal: `games/cribbage-table/docs/improvements/ideas-20261229-2206.md`. Version 1.1.0 (10).
1. **The first to 121 wins, at once.** The live game adds all three hands before it looks for a winner, and looks at the player first: in 32 of 549 simulated matches (1 in 17) it names the wrong winner. Counting now stops at the hand that wins. Cards in the messages have names ("5 H" before).
2. **A computer that thinks about the crib and about what its card gives away.** Against the 1.0.2 player on the same deals, both ways round: 0.84 points a deal better (standard error 0.10, 600 deals). The goal in the proposal was 1.0; it was not reached, and a small sweep of the weights did not help.
3. **Was that the right throw?** Your throw among the 15 possible ones with the averages of the best three, and every count of the last hand again (IR-011, "Cribbage + Hand Grader").
4. **Everything on one screen.** On a 375x667 phone the live game put its main button below the edge of the screen, drew text at 74% and let played cards cover each other. New table, board with two pegs a side, "?" with pictures, hint with its reason, undo in the play, Android Back.
5. **76 languages (English only before) and a new shopfront:** header, eight pictures, texts in 76 languages; privacy and support links, the system's review request, and the permission without which the Vibration switch did nothing on Android.

**How built.** The lead (Claude Opus 5.6): choice, design, all game code, English text, fixes after captures and review. Four Haiku agents: tests. Eight Sonnet runs: 75 languages in the game and the stores. One independent reviewer.

**Art.** One new picture (header), Codex image generation, `store/assets/cribbage-table/SOURCES.md`. The icon is unchanged (a live icon changes only by the owner's decision). `codex exec` waits for ever when its input is not closed: call it with `< /dev/null`.

**Fonts.** Nothing downloaded. Noto Sans SC/TC (SIL OFL) subsets cut from /Volumes/SSD/fonts/noto-cjk (source SHA-256 a3041811a78c361b1de50f953c805e0244951c21c5bd412f7232ef0d899af0da and 864727d210d54f2537bbe23b3a839436c3992af72de9322af5270897246bd44f); Lato Bold subset as in Spades Table.

## Found on the way
- **Independent review: no critical, 2 high, 5 medium, 3 low, all fixed.** With Reduce motion two of the three counts were never shown and the first tip never went away; the computer's card after a Go could not be seen; a double tap could deal past the count; an open menu swallowed the result of a match; card names for screen readers were English. `test_pace` keeps them fixed. The fixes were not reviewed again by a second reader.
- **By eye, not by a test:** with Larger text the count's label touched its number, and Kannada lost its second line. The language test now looks for both.
- **CI found what the Mac could not:** its Armenian letters are wider, and with Larger text the names pushed the page past the edge. Behind that was a crash: the scroll area grows with its content, every growth asked for another layout in the same frame, and that layout allowed more width, until the memory was full (`test_long_names` crashes the first version of this branch). The page now measures the window and is laid out at most once a frame.
- **"%s of %s" is wrong for many languages.** Card names have named places now, so German says "Herz Fünf" and Japanese "ハートの5". The sister games still print "Fünf (Herz)".
- **Card words of the sister games corrected here only:** suits in Galician, Azerbaijani, Malay, Bengali, Gujarati, Punjabi, Urdu and Kyrgyz; number cards in Bulgarian, Macedonian, Slovenian and Lithuanian; "Play" as a noun in Greek; a Korean button that could be read as "card wager".
- **The language test took over ten minutes** until it stopped asking every fallback font about the same letter; now 20 seconds in four parts.

## Tests (Godot 4.7.2, headless, a separate empty HOME for each file)
- 27 of 27 files rc=0, no SCRIPT ERROR, Parse Error or FAIL line, run together after the last code change.
- `test_count_out` 1,230 checks (built positions and 300 whole matches, one winner each); `test_players` 11,820 (edge 0.84, standard error 0.10; exact averages; hint reasons true); `test_matches` 222 (20 matches; the computer's choice does not change when your hidden cards do); `test_rules` against an independent count of 3,000 hands; `test_last_hand` 796; `test_undo_stress` 9,487 over 1,200 actions; `test_old_save` 104 (saves of 1.0.2 and damaged ones); `test_pace` 36; `test_long_names` 90; `test_fit` 7,266 at seven window sizes; language parts a to d 341,440 checks in 76 languages; `test_symbols` 205,584; `test_ui_sweep` 3,000 taps; also `test_journey`, `test_help_sheet`, `test_text_budget` (14, 16 and 9 words on the screen), `test_back_button`, `test_contrast`, `test_text_size`, `test_safe_area`, `test_scene`, `test_font_cover`, `test_release_config`, `test_apple_net`.
- **Existing checks changed** because the game did: `advice.gd` is gone (its checks moved to `thinking.gd`), the message lines have new texts, contrast and text size now cover the sheets as well.
- Python tools: 335 of 335 (two of them need a local port and were run outside the sandbox). Store text: 0 problems in 4,974 files. `check_discovery.py` structure PASS; `--release` not run (demand, native review and retention are not measured).
- Captures looked at: 375x667, 414x896; English, German, Greek, Arabic, Japanese, Chinese, Tamil, Portuguese, Russian and Kannada, four of them with Larger text; the eight store pictures and the header.

## Checklist rows moved
G1 and G5 (the right winner, a stronger computer), G3 and G8 (the throw explained, hints with reasons), G4 (undo), A2, X1 and U4 (suits, pegs and icons as shapes), H1 ("?"), U2, U3 and U5 (seven window sizes, 44 px buttons, Back), X4 and Z4 (76 languages, Reduce motion), O1 to O3 (pictures, header, text). H2, H3, X3 and X5 need people or a device and stay open.

## Compared with rivals (US App Store through iTunes search and customer reviews, 2026-12-29; nothing installed or played)
"cribbage offline": 164 results; "cribbage": 149; "cribbage no ads": 147; "cribbage vs computer": 139. **Ours in none of them.** Leaders: Cribbage Pro (60,648 ratings, 4.71), Cribbage Classic (31,798, 4.62), Ultimate Cribbage (30,883, 4.59), Cribbage JD (19,369, 4.73). Of 650 recent reviews of seven rivals, 275 have 1 to 3 stars; by word match 135 name advertisements, 58 rigged cards or luck, 53 the computer or its level, 13 discards or hints. We expect to lead on no interruptions, on the explained throw and on languages. We trail on ratings, muggins and counting by the player, choice of computer strength, statistics, online play and any player evidence. First 30 seconds against a rival: not compared. The stop test in `docs/discovery.json` (top 10 for "cribbage offline" within 30 days of the new name) is being missed so far.

## Not verified
Real phones and tablets, the iOS simulator, Android, VoiceOver and TalkBack, airplane mode, players of any age, whether the stronger computer is more fun, the review prompt, native review of 75 languages (least sure by the translators' own account: the words for crib, starter, peg and "Go"; Romansh, Zulu, Swahili, Khmer, Odia, Armenian, Azerbaijani). Return nudges are not built. No backup or export of progress. Printed-style court cards (founder, 2026-12-20): the shared deck does not exist yet.

## Web page
Not changed: runlumi.app/games describes the versions that are live.

## Merge
[RunLumi/game-foundry#675](https://github.com/RunLumi/game-foundry/pull/675), merged as e4e044518 with 38 of 38 checks green on the final head 85a0c8397, read before the merge. The first two CI runs failed one language test each (see "CI found what the Mac could not").

## Store (2026-12-29)
- **Build:** signed 1.1.0 (10), IPA and AAB, from 85a0c8397; main holds the same game folder (tree a746a7f75). Read back from both packages: iPhone bundle ID, version, signature, privacy manifest (Coarse Location, Device ID, Product Interaction; no tracking); Android permissions INTERNET and VIBRATE, no advertising ID. Not run on a phone or a simulator.
- **App Store: ready, not submitted.** Version 1.1.0 with build 10 VALID and attached; 50 locales with "What's New"; eight pictures in the 6.9 inch set; review notes; automatic release; name "Cribbage Table: Offline", privacy link corrected to runlumi.app. **Blocked by a sign-in:** App Privacy has no API, and this is the first iPhone build of the game with usage statistics. The browser pane was signed out at 22:04 and 23:45 (UTC+7). 1.0.1 (8) stays live, with the wrong winner and without suits.
- **Google Play: ready, not sent.** Nothing was uploaded or changed. Play Console is signed out as well (22:58 and 23:45, UTC+7), and the Data safety form still describes a game that sends nothing, which would be false for this build. 1.0.1 (8) stays live.
- The owner was notified at 22:10 and 23:05 that the sign-ins are needed.

## For the next run
1. **After a sign-in to App Store Connect:** App Privacy (coarse location, device ID, product interaction; analytics, not linked, no tracking), then `STORE_VERSION=1.1.0 python3 tools/store_catalog/asc_submit.py $STORE_OUT/apple_apps.json cribbage-table`. The same frees 13 more finished iPhone versions.
2. **After a sign-in to Play Console:** Data safety as for Spades Table (approximate location, app interactions, device or other IDs; collected, not shared, optional, analytics, encrypted in transit, deleted within 90 days), privacy policy https://runlumi.app/games/privacy/, terms https://runlumi.app/games/terms/; then, from the repository root with the runbook's variables, `python3 /Volumes/SSD/game-foundry-builds/cribbage-2206/play_all.py` (one edit: bundle, 87 listings, header, eight pictures, notes, full rollout).
3. Live iPhone card games with missing suits and no update ready: Gin Rummy and Pyramid.
4. Sister games: card names with their own order ("Herz Fünf"), the corrected card words listed above, and the once-a-frame layout. Look first whether a wide font can widen their page.
5. Cribbage: counting your own hand and muggins, asked for by experienced players in reviews of rivals.
6. By alternation the next run is NEW, unless a forcing rule holds; Google's limit for new apps ends about 2027-01-02. IR-025 (Shogi) is the next idea.
