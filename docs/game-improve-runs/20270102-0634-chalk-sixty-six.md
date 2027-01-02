mode: new

# Launch-factory run 20270102-0634: Chalk Sixty-Six (IR-170, Schnapsen / Sixty-Six)

**Demand not validated. Age fit not validated. Nobody in the audience has played it. Not signed, not uploaded, not submitted. Not counted as complete.** Rank 90 in the queue. Store name "Chalk Sixty-Six: Schnapsen", `com.streamentry.chalksixtysix`, 1.0.0 (1).

**What stops a submission: it needs a Mac.** Built on the owner's Windows PC (run 20270102-063449-62354), which has no macOS, Xcode, Android SDK, upload keystore, store keys or image generator: no signed build, no banners, no store record, and the stores were not read. Review gates: rules pass; distinct from siblings on code and captures, with a risk that remains for the account; **not shown to be better than the strongest rival** (see Review).

**Why this one.** Ranks 78, 79 and 81 to 89 were passed over, and rank 80 is closed by the owner; each reason is in `games/chalk-sixty-six/DESIGN.md` (feel that cannot be judged without a phone, overlap with existing games, a timed conveyor, suite candidates, dictionary rights, too little content, facts nobody here can check). Schnapsen has no sibling in the catalog. On the Austrian App Store, 119 of the 150 newest reviews of the most-rated Schnapsen app have three stars or fewer, and most of those read say the cards are not dealt at random; 76 of 111 for the second app. Only the newest reviews, one storefront, one reading. Whether any rival's deal is in fact unfair is unknown, and nothing in the game or its listing says so.

**Screen, rivals, advantage, where it loses, stop condition:** `games/chalk-sixty-six/DESIGN.md` and `games/chalk-sixty-six/docs/CONTRACT.md`. In short: the pack is shuffled once before the first card and can be opened after every hand (all 20 cards in order, and where each went); a tally counts what each side was dealt since install; the computer player is handed only its own seat's view. A fingerprint of the shuffled pack is shown before the first card and can be recomputed from the opened pack. All of these are hypotheses about what players want. schnapsen.at already shows a fingerprint before the deal and publishes its method, and is stronger on that point. It loses on online play, tournaments, German-suited cards and the four-player game. No rival was installed or played.

**How built.** A written contract (`docs/CONTRACT.md`) between the agents. One agent built the rules, the deal, the computer players and the hint with their four tests; one built the screens; one prepared the store files, registrations and pictures (this log's first draft). Only the shared kits and the language loader were copied from the repository; `DESIGN.md` lists what is the game's own.

**Rules.** Austrian Schnapsen for two as pagat.com and the German Wikipedia describe it; both were read on 2027-01-02 through a fetch tool that returns a summary with quotes, not the raw pages. Every point is in `games/chalk-sixty-six/docs/RULES-NOTES.md`. One choice is not settled by a source: closing before the first lead is allowed. A 66 nobody called now counts for nothing, as pagat.com words it; the first build was more lenient.

**Art.** Cards, court figures, table, slate and marks are drawn by the game's own code; the icon by `art/make_icon.py` (Pillow). No picture was made by an image model. Store pictures in `store/assets/chalk-sixty-six/v1/`: icon 1024 and 512, Play feature graphic, lockup (`tools/brand/brand_kit.py`, from the game's own icon, `apply_to_game` off so the game's adaptive layers stay as `make_icon.py` wrote them), and eight screenshots captured from the running game through `tools/brand/store_shots.py` (raw 1290 by 2796, framed for the App Store, framed 1080 by 1920 for Google Play). **Both App Store banners are missing**, and they are a gate.

**Fonts.** Caveat and Source Sans 3 (SIL OFL, licences in `fonts/`; sources and SHA-256 in `DESIGN.md`). Chinese: subsets of Noto Sans SC and TC (SIL OFL, from github.com/google/fonts) built by `games/chalk-sixty-six/tools/make_cjk_fonts.py`. Arabic, Hebrew, Hindi, Thai, Japanese and Korean use the device's fonts; where there is none the game shows English and keeps the choice.

**Languages.** 36 registered, no Vietnamese. All 35 translations are machine drafts, native review pending; nobody who speaks the languages has read them.

## Store pictures: what is in them
`mid`, `marriage40` (king and queen of trumps on offer), `closed`, `pack_mid` (all twenty cards on one screen), `tally_many`, `home_mid` (a Bummerl under way, with chalk dots), `help`, `large_home`. Made from the running game; English only. The last three are scrolling pages and cut a line at the lower edge. The tally picture shows the counts of seeds 1 to 1000 as they fell, with royal marriages 23 to 39: chance, but perhaps not the best store picture.

## Review
A separate reviewer with its own referee, written from the sources before reading the rules file, tried to break the first complete build.
- **Held up:** 252,195 hands and 3,562,423 actions with no disagreement except the unsaid 66 named above; 93,491 hints, none false; 110,339 computer moves, none illegal, no wrong claim; the opened pack right in 200 hands with 249 forced restarts; 42,000 hostile actions on the real screen without a script error.
- **Found, 2 high:** the game was English only while the listing said 36 languages; the claim that no rival or sibling shows anything like this was untrue (schnapsen.at, and the deal tallies of Gin Rummy Table, Prop & Cop and Rooftop Two). **7 medium:** an edited save could be played on, the result could fail to appear after the help sheet, no trump mark after closing, the unsaid 66, weak support for play by ear, an untrue line about statistics, note lines with scores and invented people. **6 low.**
- **Fixed with tests** in the same run, apart from what is under Not verified. **The fixes were not reviewed again.**
- **Likeness:** 12 to 18 % of its own lines are identical to each of seven sibling card games (Night Train Durak 17.5 %); measured before the fixes. Judged not to read as the same template. One more card game from this account can still be read as 4.3(a).
- **Better than the strongest rival: not shown.** By the listings it leads on no ads and on what it shows of the deal, and loses on German-suited cards, online play, tournaments and the four-player game. Nothing was played side by side.

## Checks
Build PC, Windows, Godot 4.7.2 headless, 2027-01-02, after all translations and the merge of main:
- Game suite 22 of 22 files (18 shared, 4 independent). Engine tests at default sizes: rules 31,600,061 checks over 200,000 hands against a second referee, deal 34,260, computer players 27,735, hints 89,549; counted in the run before the translations. Strength, 2,000 Bummerls per pairing: Resi beats Poldi 86.5 %, Franz beats Resi 79.8 %, Franz beats Poldi 94.5 %.
- The sibling list was synced after that run; the four files it can touch were run again and pass.
- Tool tests 470 pass (1 skipped); discovery, kit, telemetry, languages, release audit and site checks pass. `check_discovery.py --release` fails, as it must: demand not measured, no native review.
- Found while looking at the translated screens and fixed with tests: a sentence in the old language stayed on the table after a change of language; the second of two marriages shown by the computer lay under its cards; two button texts (French, Malay) were too wide for the smallest phone.
- Looked at on screen: German, Arabic, French, Hindi and Chinese, eight pictures at 375 by 667. The other 30 languages only through the tests.
- CI: see the pull request.
- The site build also refreshed the pages of Odd Bloom, Quiet Camp and Vowel Garden, whose store taglines changed on main earlier the same day.

## Not verified
Any phone, tablet or simulator; iOS and Android builds of any kind; sound and haptics; motion; VoiceOver and TalkBack; high contrast by eye; airplane mode; players of any age; rivals in play; the review prompt; the statistics switch (it appears only in a build with the telemetry settings file, and this build has none); native review of 35 languages; search keywords against real search data; the name on Google Play and in a trademark register; speed on a phone. Return reminders are not in this build (no native bridge), so nothing is asked or sent; the note lines have not been read by a person.

## Stores
- **App Store: nothing done, store not read.** No record, no signed build, no banners.
- **Google Play: nothing done, Play Console not read.** No signed bundle. Weekly limit for new apps (last refusal recorded 2026-12-30), older finished games first.
- The store screenshots in `store/assets/chalk-sixty-six/v1/screenshots/` come from the real build on Windows through `tools/brand/store_shots.py`.
- Support link in the listing: https://runlumi.app/games/chalk-sixty-six/ ; the page does not exist until the site is built and deployed.

## Next
On the Mac: merge after CI, sign, make both banners, create the records, submit; Google Play after the older games. Stop rule: fewer than 30 installs 60 days after going live, or a store calling the game repetitive.
