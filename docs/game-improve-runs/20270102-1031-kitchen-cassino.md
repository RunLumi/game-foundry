mode: new

# Launch-factory run 20270102-1031: Kitchen Table Cassino (IR-172, Cassino)

**Demand not validated. Age fit not validated. Nobody in the audience has played it. Not signed, not uploaded, not submitted. Not counted as complete.** Rank 95 in the queue. Store name "Cassino Offline: Kitchen Table", `com.streamentry.kitchencassino`, 1.0.0 (1).

**What stops a submission: it needs a Mac.** Built on the owner's Windows PC (run 20270102-103126-74464), which has no macOS, Xcode, Android SDK, upload keystore, store keys or image generator: no signed build, no banners, no store record, and the stores were not read. **Not shown to be better than the strongest rival.**

**Why this one.** Ranks 91, 93 and 94 were passed over: rhyme and metre cannot be translated, so the game could not meet the language rule, and the search shows almost nobody looking; a trivia deck needs a large checked and localized question bank; a bilingual word match would be its own translations, which nobody here can check. Rank 92 is closed by the owner. For Cassino, the most-rated rival on the US App Store (311 ratings, 3.74) had 92 of its newest 130 reviews with three stars or fewer on 2027-01-02, most about a computer that seems to cheat, rules that differ from the ones the player knows, and ads. One storefront, one reading; the reviewer could not load the review feed again, so nobody has checked that count a second time. Whether any of it is true of that app is unknown and nothing in the game or its listing says so.

**Brief, rivals, advantage, where it loses, stop condition:** `games/kitchen-cassino/docs/CONTRACT.md` and `games/kitchen-cassino/DESIGN.md`. In short: every take is written card by card as a sum, builds are held by a clothes peg and judged by one rules engine for both sides, the score prints on a receipt that names the card behind each point, and the deck can be turned face up after the hand. The first brief claimed more than that; the review found three more rivals whose listings already state explained moves, enforced builds, a computer limited to its own cards and no ads, and the brief was corrected. It loses on multiplayer, on more than one opponent, on rule variants and on ratings. No rival was installed or played. Stop: under 30 installs 60 days after going live, or a store calling it repetitive.

**How built.** A written contract between the agents. One built the rules, shuffle, computer players and hint with their four tests; one built the screens; translators wrote 35 languages; a separate reviewer tried to break the first complete build. Only the shared kits and the language loader were copied from the repository.

**Rules.** Cassino for two as pagat.com describes it (read 2027-01-02 through a fetch tool that returns a summary). Where pagat is silent: one build of each value on the table, a build cannot be raised to a value already there, and a build belongs to whoever last changed it. The first two are on the help card.

**Art.** Cards, court figures, relatives, table, clothes peg and marks are drawn by the game's own code; the icon by `art/make_icon.py` (Pillow). No picture was made by an image model. Store pictures in `store/assets/kitchen-cassino/v1/`: icon 1024 and 512, Play feature graphic, lockup, and eight screenshots captured from the running game through `tools/brand/store_shots.py`. **Both App Store banners are missing**, and they are a gate.

**Fonts.** Bitter and Commissioner (SIL OFL, copied from games already in this repository, licences in `fonts/`). Chinese: subsets of Noto Sans SC and TC (SIL OFL), built by `games/kitchen-cassino/tools/make_cjk_fonts.py` from the sources already on the build PC.

**Languages.** 36, no Vietnamese. All 35 translations, of the game and of the listing, are machine drafts with native review pending.

## Review

A separate reviewer with its own referee, written from pagat.com before reading the rules file.

- **Held up:** about 6.1 million legality checks over 3,100 random hands and 11,000 built positions with no difference except the house choice named above; about 47,000 taps on the real screen, 248 quit-and-resumes and 900 damaged saves with no script error, lost card or soft lock; 72,000 hints with no false reason; the computer cannot reach hidden cards; screens and code not one template with its closest siblings (4.8 % of long lines equal to Chalk Sixty-Six, 1.8 % to Spades Table, 1.3 % to Hanafuda Garden).
- **Found, 2 high:** a double tap on the help card could play a move the player never confirmed (there is no take-back); the store description followed the Chalk Sixty-Six listing (7 of 24 sentences identical). **6 medium:** a double tap could skip the receipt; refusal lines naming wrong numbers; a raise that silently took a second build; the marked take could leave points behind; a separator that read as multiplication; help without core build rules. **9 low**, among them sums reordering in right-to-left languages.
- **Fixed with tests** in the same run; the listing was written again and shares no sentence with that one. **The fixes were not reviewed again.**

## Checks

Build PC, Windows, Godot 4.7.2 headless, 2027-01-02:

- Game suite 23 of 23 files after the fixes and all translations. Engine: rules 20,753 checks over 20,000 random hands, deal 1,064, hint 60 over 4,000 positions, computer players 2,654. Crafty beat Careful in 41 of 64 games, Careful beat Gentle in 367 of 400. Computer players against each other; how hard they feel to a person is unknown.
- On the merged tree: 481 tool tests, discovery, kit, telemetry, language, font, release-audit, site content and site Worker checks pass. `check_discovery.py --release` fails, as it must: demand not measured, no native review.
- `main` gained a one-colour Android icon rule during the run; `icon_mono.png` was added (a design in `tools/store_catalog/mono_tables.py`), judged at 48 px on a computer screen only.
- Screens looked at in German, Arabic, French (Canada), Russian, Japanese, Simplified Chinese, Hindi and Thai at 375 by 667. The other 28 languages only through the tests.

## Not verified

Any phone, tablet or simulator; iOS and Android builds of any kind; sound and haptics; motion; VoiceOver and TalkBack; right-to-left by a reader of the language; airplane mode; players of any age; rivals in play; the review prompt; the statistics switch in a build with the telemetry settings file; native review of 35 languages; search keywords against real search data; the name on Google Play and in a trademark register; speed on a phone (level 2 was measured on the desktop only). Return reminders are not in this build (no native bridge), so nothing is asked or sent; the note lines have not been read by a person.

## Stores

- **App Store: nothing done, store not read.** No record, no signed build, no banners.
- **Google Play: nothing done, Play Console not read.** No signed bundle. Weekly limit for new apps (last refusal recorded 2026-12-30), older finished games first.
- The support link in the listing, https://runlumi.app/games/kitchen-cassino/, does not exist until the site is deployed.

## Next

On the Mac: merge after CI, sign, make both banners, create the records, submit with automatic release; Google Play after the older games.
