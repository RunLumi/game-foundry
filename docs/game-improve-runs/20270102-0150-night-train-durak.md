mode: new

# Launch-factory run 20270102-0150: Night Train Durak (IR-161, Durak)

**Demand not validated. Age fit not validated. Nobody in the audience has played it. Not signed, not uploaded, not submitted. Not counted as complete.** Rank 77 in the queue. Store name "Durak Offline: Night Train", `com.streamentry.nighttraindurak`, 1.0.0 (1).

**Three things stop a submission, and two need the owner.**
1. **Needs a Mac.** Built on the owner's Windows PC, which has no macOS, Xcode, Android SDK, upload keystore, store keys or Codex: no signed build, no banners, no store record, and the stores were not read.
2. **Not shown to be better than the strongest rivals.** Durak Online 3D (1,144 US ratings at 4.59) and Durak game (745 at 4.59) have online play and, by their listings, 24- and 52-card decks. This game is for one person, 36 cards. What it leads on by the listings and reviews: no coins, purchases, ads or account; house rules as switches; a ticket that punches out beaten cards; computer players limited to their seat's view. Listings and public reviews only; nothing was installed or played, and Russian-language reviews were not analysed.
3. **Open 4.3(a) rejections.** Apple cited guideline 4.3(a) for Killer Sudoku Table 1.1.0, Cage Hearth and Kropki Pairs since 2026-12-31; two still wait for the owner's answer. The task stops new submissions until the owner responds. The reviewer of this run measured 17.0 % of this game's own script lines as identical to one of five siblings (8.9 % for lines of 25 characters or more; `i18n.gd` 95 %, `page.gd` 24 %, `main.gd` 13 %) and judged screens, icon, menu and help not to be one template.

**Why this one.** Ranks 65 to 76 were passed over; each reason is in `games/night-train-durak/DESIGN.md` (decks this PC cannot draw and judge, suite candidates, modes of existing games, licensed or money themes). Durak is a new concept with no sibling in the catalog. The most-rated offline rival in the US stands at 3.03 from 2,853 ratings, and its reviews complain about coins, purchases, ads and an app that will not open. mac-foundry and app-foundry were not considered: nothing for them can be built or pictured on this PC, and their instructions were not read in this run. Before choosing and again before the pull request, branches and open pull requests were read; nobody had started this entry.

**Screen, rivals, advantage, stop condition:** `games/night-train-durak/DESIGN.md`.

**How built.** The lead (Claude Fable 5.2): choice, brief, a written contract between rules and screens, English store text, records. One agent built the rules and the computer players against the contract, one the screens, several translated 35 languages (game and store, two rounds), one reviewed with its own referee, one fixed the findings. Nothing was copied from a sibling's game code except the language loader and the shared kits.

**Art.** Cards, the twelve court figures (tea boy, conductor, stationmaster), the compartment and the icon are drawn by the game's own code and `art/make_icon.py`. No Codex picture was made. **Both App Store banners are missing**, and they are a gate.

**Fonts.** Oswald and Commissioner (SIL OFL, licences in `fonts/`); Chinese subsets cut from Noto Sans SC and TC.

## Found on the way
- **A hint's sentence must be checked as a whole against the whole state.** The reviewer found the stated reason untrue in 922 of 68,722 hints (1.3 %), for example "Your lowest card that beats it" when a lower one did. The hint now tries reasons in a fixed order and gives the first whose whole sentence holds; `test_ai` re-checks every sentence in 21,000 positions (2 to 4 players, all 24 switch combinations): 0 untrue. About 3 % of hints get the plain "What a sharp player would do here."
- **A stronger level must be measured in the same seat on the same deals, per table size.** The first Sharp was the fool as often as Steady with three and four players (31.6 % against 31.3 %; 22.9 % against 23.2 %). Sharp now tries out possible deals of the unseen cards once the deck is empty. Paired measurement, 3,000 hands a row: two players 20.5 % against 40.1 %, three 13.6 % against 30.8 %, four 8.5 % against 23.2 %; with transfer on 21.1 / 45.7, 13.0 / 32.1, 7.6 / 21.2. While the deck lasts Sharp plays as Steady. The store text said Sharp "plays the end of a two-player hand exactly"; that was no longer true in every case and was changed in all 36 listings to "thinks the end of a hand through".
- **A settings section for reminders that a build cannot send is a false promise.** This build has no notification bridge, so the section is hidden, nobody is asked for permission, and no listing or picture mentions reminders. The 44 lines and their rules stay in the code, tested, for a build with the bridge.
- **The number of glasses on the table was wrong after changing the number of players** (104 of 300 tries): the table was laid out only when the window changed size.
- **Table cards were 37 to 40 px glyphs under a full hand, and tall phones showed a mostly empty table.** Table cards are now full faces of at least 44 px; on tall screens the deck and the pile move above the six places. With one or two pairs played the lower half of a tall table is still empty.
- **"Start a new journey" wiped the record with one tap;** it now asks for a second tap.
- Printing Russian review text crashed Python on this PC (cp1252), which is why the Russian reviews were not read; set `PYTHONUTF8=1` first next time.

## Independent review (fresh context, own referee in Python, before the fixes)
Verdict: not ready to propose. Rules: no disagreement in 24,000 hands, 3,060,381 moves. Hidden information: clean over 94,684 decisions. Scene: 75,613 actions and 2,140 hostile save files, no crash and no stuck state.
**Fixed after the review, with tests:** everything under "Found on the way", and hand strips under 44 px, a clipped mark with four players, missing spoken names (trump, deck count, route, both sheets), a wrong refusal reason, blank waits while a computer player passes, a help line that ignored a switch, the keyword "seniors".
**Not fixed, recorded:** rivals' online play and deck sizes (see above); the play screen is not mirrored in right-to-left languages, and Arabic fell back to a smaller system font; a hand of more than 24 cards shows about 39 px a card; Sharp does not use which suits a defender failed to beat; several Sharp moves in a row are chosen before the screen updates (each under 40 ms on a desktop, unknown on a phone); the "10" index crowds the pips at 60 px. **The fixes were not reviewed again.**

## Tests (Godot 4.7.2 for Windows, headless, a fresh `APPDATA` for the run)
18 of 18 files pass on the final scripts, translations and fonts (`tools/run_game_tests.sh games/night-train-durak`, run by the lead after all changes): rules 4,766,949 checks, computer players 264,081 (hidden information, every hint sentence, Sharp against Steady in the same seat and deals for two, three and four players, time per move), words 1,195, layout 1,699, flow 934, languages 2,033 in 36 languages, menu links 1,420, nudge rules 716, cards 286, help 119, save 97, scene 53, release configuration 46, UI sweep 3,000 taps, contrast, text size, safe area, and the telemetry kit's network test. 0 failures. An earlier run of the same suite, started while the translations were still being written, failed the language test (Chinese fonts cut before the last strings were in); fonts rebuilt, then this run.
Repo checks run here: the tool tests (`python -m unittest discover -s tools/tests`: 468 tests after merging main, OK, 1 skipped), `check_discovery.py` (structural check: PASS, not a release approval), `sync_foundry_kit.py --check --all`, `sync_foundry_telemetry.py --check --all`, `sync_parlor_kit.py --check night-train-durak`, `i18n_pipeline.py --check-all` and `--font-audit all` (0 problems), `release_audit.py --strict` (exit 0), `site.py --check` (content ok). `check_discovery.py --release night-train-durak` fails as it must: demand is not measured, and neither the languages nor the page have been reviewed by a person. `tools/store_catalog/check_i18n.py` and `qa_checks.py`: not run.
Captures looked at by the lead: the play screen at 375 by 811 and 375 by 600 with 16 cards, the card sheet, the menu and the icon sheet, and two of the eight store pictures (the building agent looked at all eight, the feature graphic and the lockup). By the building agents: 16 more at five sizes.

## Not verified
Any phone, tablet or simulator; iOS and Android builds of any kind; sound and haptics; motion; VoiceOver and TalkBack; High contrast by eye; airplane mode; players of any age; rivals in play; the review prompt; the statistics switch (only in a build with the telemetry settings file); native review of 35 languages; Russian-language reviews of rivals; search keywords against real search data; the name on Google Play and in a trademark register; speed on a phone. Return reminders are not in this build (no native bridge), so nothing is asked or sent.

## Stores
- **App Store: nothing done, store not read.** No record, no signed build, no banners.
- **Google Play: nothing done, Play Console not read.** No signed bundle. Weekly limit for new apps (last refusal recorded 2026-12-30), older finished games first.
- The store screenshots in `store/assets/night-train-durak/v1/screenshots/` come from the real build on Windows through `tools/brand/store_shots.py`.
- Support link in the listing: https://runlumi.app/games/night-train-durak/ ; it answers 404 until this pull request is merged and the site deployed.

## Next
The owner decides whether a new card game goes to the stores while the 4.3(a) rejections are open and without proof against the online rivals. If yes, on the Mac: merge after CI, sign, banners, submit; Google Play after the older games; after a 4.3(a) rejection stop and tell the owner. Next open queue entries: 78 and on; 65 (Truco) and 60 (French Tarot) still need drawn decks.
