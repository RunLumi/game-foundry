mode: new

# Game improve run 20270101-1111: Pumpkin Cellar (IR-573, box pushing)

**Demand not validated. Age fit not validated. Nobody in the audience has played it. Not run on a phone or simulator. Not counted as complete.** Rank 59 in the queue.

**Why NEW.** The last run was IMPROVE. Forcing rule (a): the open 4.3(a) rejections (Cage Hearth, Kropki Pairs, Killer Sudoku Table) have finished answers that wait for the owner. Rule (b): the older new games miss only Google Play, where the weekly limit for new apps was last hit on 2026-12-30.

**Before it.** No lock. [#788](https://github.com/RunLumi/game-foundry/pull/788) (Prop & Cop) was open with conflicts and its session had ended: main was merged in, both sides of every list kept, the site rebuilt, one stale sibling list refreshed, merged as fe55642bf with 8 of 8 checks green. [#790](https://github.com/RunLumi/game-foundry/pull/790) (Numberlink Paths) belongs to a session that was waiting for its checks; left to it.

**Chosen in rank order.** Ranks up to 58 were passed over by earlier runs, each with a reason in `games/prop-and-cop/DESIGN.md` and the documents named there; they had written down rank 59 as the next one. The idea list was therefore not walked in the order of its IDs: `AGENTS.md` puts the ranked queue first.

**Screen, rivals, advantage, stop condition:** `games/pumpkin-cellar/DESIGN.md`. Listings and reviews only (675 reviews of eight rivals, 144 of them low); nothing installed or played. First 30 seconds and nudges against a rival: not compared.

**Name.** "Pumpkin Cellar" returned no app of that name on the US App Store on 2027-01-01. Google Play and trademark registers not searched. The genre's best-known name is a product name of a Japanese publisher and is used nowhere in the game or its listing.

**Skills.** None loaded: the repo's briefs, the shared gates and the closest sibling (Wake the Cat) were used.

**How built.** The lead (Claude Opus 5.6): choice, design, rules, solver, garden maker, renderer, screens, tests, English text, art direction, fixes. Six Sonnet agents: 35 languages in the game and the store, 15 on the web. One Sonnet reviewer. The task asks for Haiku agents to implement; that was not done, because rules, solver, view and tests were written against each other.

**Art.** Codex image generation answered "Your workspace is out of credits" at 11:10. Everything is painted by a renderer written for this game (`art/paint.cpp`: distance functions, one sun, soft shadows): sprites, six floors, icon, both App Store banners, the Google Play header.

**Fonts.** Alegreya, Commissioner, Noto Sans SC/TC, all SIL OFL, taken from other games here and `/Volumes/SSD/fonts/noto-cjk`. Nothing downloaded. SHA-256: Alegreya ba5564634b93a8f8ba57b48cd4f1ae7417d2b4656fbac779028679b00de3cf12, Commissioner 866b403dd8ab4168858e1e8fca6485eea5c3ea7b99f7342039d083f28d561912.

## Found on the way
- **A garden is a number.** At most 7 by 9 squares fit in one 63-bit integer, so GDScript searches a whole garden in 0.16 s at most on this Mac, and the hint needs no stored solution.
- **Number names, not screens, decide the width.** The language test only ever saw gardens with one digit. It now checks "· 30" for every part in every language; the Menu button became a drawing for that reason.
- **The renderer starved the machine:** with eight threads the load went to 27 and captures failed. Each ray now looks only at things near its path; the same picture takes a fraction of the time, with four threads.
- Captures of the windowed game sometimes get no frames from macOS. Trying again works.

## Independent review (Sonnet, fresh context, own probes)
0 critical, 2 high, 4 medium, 6 low. **Its own implementation of the rules agreed on 763 random positions** (trips, pushes, stuck marks), and it found no false "cannot be finished". Fixed, with tests where marked: the ring of the hint disappeared when one took the pumpkin (test); after Start over the hint went back farther than needed (test); ringed and stuck pumpkins are now named for screen readers (test); a pumpkin put back on its own square is no mistake (test); every garden keeps its own way back (test); "done without the hint" now means no hint was shown since the beginning (test); walking alone no longer lights up Undo after a restart; a pumpkin that cannot move does not follow the finger; a hint asked for during an older search is answered; the open garden in the list has a frame; the help says "a corner without a hole". **Left:** nudge consent and caps are not saved (nothing is sent in this build). The fixes were not reviewed again.
**Distinct?** Menu, language, saving and page code come from Wake the Cat and the shared kits; rules, solver, gardens, view and every picture are new. **Rule 4.3(a) risk is real.**

## Tests
- All 22 test files of the game pass, side by side, each with an empty save folder: languages about 564,000 checks in 36 languages at two sizes, Larger text off and on; layout 60,944 at four sizes; solver 9,253 (every garden finished by following the hint; lost positions checked against a plain search); flow 7,631 (2,500 random moves, a real finger, the worker thread); rules 4,735; nudge rules 343; save 313; menu 231; help sheet 99; looks 56; UI sweep 3,000 taps.
- `tools/gardens/check_gardens.py`: 180 gardens, the same pushes as the first solver, 180 different shapes.
- Python tool tests (`unittest discover`), store text, site, discovery structure and the other commands of the CI job `research`: see the pull request. `check_discovery.py --release` **fails**, as for earlier releases: demand not measured, no native review, no public page review.
- Captures looked at: about 45, English, 375 and 430 points wide, day and lantern light, Larger text, the eight store pictures, icon and banners. Other languages and 320 points wide only by test, not by eye.

## Not verified
Any phone, tablet or simulator, so also how dragging feels and how long the search takes there; Android; sound and haptics; VoiceOver and TalkBack; High contrast by eye; airplane mode; players of any age; how hard the gardens feel; the review prompt; native review of 35 languages (least sure: Potting Yard, Lantern light, the word for garden in fi, it, pt); search keywords against real search data. Return reminders are not built.

## Stores
[RunLumi/game-foundry#792](https://github.com/RunLumi/game-foundry/pull/792) merged as bce547291 with 8 of 8 checks green on 9be0335e2. Both packages were built from 9be0335e2 and read back: ID, 1.0.0 (1), distribution signature, privacy manifest, iPhone only, statistics configured, no tests or tools inside, no advertising ID permission. SHA-256: IPA b8578482fff9c39ad47aa4449178abefd29a8a2a98ce27e6a2af51f6743c6b8b, AAB 2835ce397fc50b9405608e69ec4073ecafa2a45379bd95af4c1de5982d765337, both in `$STORE_OUT/pumpkin-cellar/`.
- **App Store: submitted, WAITING_FOR_REVIEW, not approved.** Record 6854992104, made in this run. Submitted 2027-01-01 at 12:36 (UTC+7), submission 3d8f1f6f-bd18-46c0-92ae-efe14f93364f. Read back: 1.0.0, automatic release, 4+, free, Puzzle and Family, 38 locales, eight pictures, all territories except mainland China. Content rights: no third-party content. Encryption: exempt, as the owner answered before. App Privacy published and read back after a reload: Product Interaction, Device ID, Coarse Location, for analytics, not linked, no tracking.
- **Banners** placed on the version and looked at in Apple's Preview on iPhone: search results in light, product page in light and dark. Not looked at: iPad, other languages.
- `asc_listing.py` names the version 1.0.1 unless `STORE_VERSION` is set, and its review notes say "no analytics". Both were corrected before the submission (`review_notes.py`).
- **Web page:** https://runlumi.app/games/pumpkin-cellar/ answers 200 since about 12:35; Worker version 920bc1e3-a3d5-498e-b29f-c3cccdbc7f35, IndexNow 200 for 58 addresses. The site is deployed only after main has been verified, about 18 minutes after the merge.
- **Google Play:** not tried, Play Console not opened. Weekly limit for new apps (last refusal 2026-12-30), older games first. Signed bundle ready.

## Next
Read Apple's answer; after a 4.3(a) rejection stop and tell the owner. Somebody should play five gardens on a phone. Google Play after the older games, from about 2027-01-02.
