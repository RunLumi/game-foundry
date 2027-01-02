mode: new

# Launch-factory run 20270101-1630: Queen & Cover (IR-180, carrom)

**Demand not validated. Age fit not validated. Nobody in the audience has played it. Not counted as complete.** Rank 63 in the queue.

**Why this one.** The simulator tool refused this scheduled session again ("Mobile simulator tools require an attended session, and nobody is at this one."), so no app-foundry product can get store pictures; no mac-foundry niche passes the production gate (0 paid commitments). Rank 63 was the next open entry. For "carrom" seven of the first ten US results have under 1,000 ratings, for "carrom offline" eight; one online game leads everything.

**Name.** "Carrom Offline: Queen & Cover": the game first. No app of that name was seen in the US search of 2027-01-01; Google Play and trademark registers not searched.

**Screen, rivals, advantage, stop condition:** `games/queen-and-cover/DESIGN.md`. Listings and reviews only; nothing installed or played. First 30 seconds and nudges against a rival: not compared.

**How built.** The lead (Claude Opus 5.6): choice, rules, physics, players, drawing, screens, tests, English text, fixes. Five Sonnet agents: 35 languages in the game and the store. One Sonnet reviewer.

**Art.** Icon (third of three), three portraits, the cafe and both banners (each one of two) by Codex image generation; the board by `art/make_board.py`. The people are invented.

**Fonts.** Rozha One, `github.com/google/fonts` `ofl/rozhaone/` (SIL OFL, SHA-256 `8491b838c31f30272aa6da67e4749afabab8297db82a055fd2d0aa689f500ee3`); Fira Sans, `ofl/firasans/` (SIL OFL; SemiBold `db0321f83eb3e9f527b8af384a1b3fefdc1039cf2b06fd39b3f61492bda9561c`, ExtraBold `0a26cff904d790f7ade2bffaf227b5fecdbeffdac1695fdbd640e086fe4e7152`); both now in `/Volumes/SSD/fonts/`. Noto Sans SC/TC from there (SIL OFL).

## Found on the way
- **Let equal players play each other.** Homi against Homi was 22 to 2: left and right were not exchanged for the far seat. No other test had noticed. Now 29 to 31, and a test turns a board round.
- **Overlap is not touch.** A glancing touch that was first noticed after the closest point was ignored, and a bounce was cut off at the rail instead of reflected. Both made the aiming line wrong in about 1 of 100 strokes. Blows are now worked out at the moment of the touch.
- **Rules have corners.** The queen and the other side's last piece in one stroke passed the turn while she waited for her cover; both last pieces in one stroke were worth nothing, so a one-board match never ended.
- **A page that runs from right to left still has a board.** In Arabic "left" stood on the right, and the slider would have run backwards.
- **Text measured with the final fonts:** with the Chinese fallback attached, lines are taller and the board was 5 points under the limit on the shortest screen.

## Independent review (Sonnet, fresh context, own referee)
1 critical, 3 high, 5 medium, 5 low. Its referee played 40,000 boards (791,511 strokes) without a difference. Fixed, with tests where code changed: a setting changed while discs move wrote a half-moved board, which could cost the match; the hint ringed the opposite corner for player 2, and sometimes another piece than the one that goes in; a late hint overwrote the player's line; after taking back for two the sentence addressed the wrong person; alone, misses could be taken back out of the count; the menu did not say when a choice counts; help and store text left out what a foul and the last piece cost. Left: in about 4 of 100 endings with one piece each and the queen, both sides following the hint need more than 30 strokes; the slider has no visible word; either of two players can take a stroke back. The fixes were not reviewed again.
**Distinct?** Share of identical non-blank lines without the shared kit, foundry and telemetry code (reviewer): 31 % with Puffin Pier, 40 % with Rooftop Two; with them 63 % and 68 %. **Rule 4.3(a) risk is real**; the reviewer calls it moderate.

## Tests (Godot 4.7.2, headless, a separate empty HOME for each file)
21 of 21 files pass: languages about 427,000 checks in 36 languages, physics 61,500, rules 23,000, layout 7,900 at five sizes, aiming line 2,060 on 600 boards, players 1,000, flow 316 with 600 random moves, UI sweep 3,000 taps. 423 tool tests pass. `qa_checks.py` fails T4 (`OS.shell_open` for the privacy and support links) and Z2 (no puzzle count), as for Rooftop Two; not a CI job.
Strength, 60 boards each: Homi against Nilu 54, Tara against Homi 55, Tara against herself 29.
Captures looked at: about 50, in English, Arabic, Hebrew, Hindi, Japanese, Korean, German, Russian, Thai and Chinese; day and evening; 375 points wide; Larger text; the eight store pictures, both banners and the icon.

## Not verified
Any phone, tablet or simulator; Android; sound and haptics; speed of the hint on an old phone; VoiceOver and TalkBack; High contrast by eye; airplane mode; players of any age; how strong the three are against people; whether people who know the board miss the flick; the review prompt; native review of 35 languages (least sure: the words for striker, cover and piece); search keywords against real search data. Return reminders are not built.

## Stores
- **App Store:** Apple ID 6855067360. Build 1 from `2cd85c474` (CI 8 of 8) submitted at 17:28 (UTC+7), submission `4d12906a`. Read back WAITING_FOR_REVIEW for the version and both banners; release after approval; 38 locales; eight pictures; free; all territories except mainland China; 4+. App Privacy published and read back (Device ID, Product Interaction, Coarse Location: analytics, not linked, no tracking). Banners looked at in Apple's Preview: iPhone search results and product page in light and dark; iPad product page in both directions, light. Not looked at: iPad search results and dark, iPhone Duo, other languages.
- **Google Play:** not tried, Play Console not opened. Weekly limit for new apps (last refusal 2026-12-30), older games first. Signed bundle ready (SHA-256 `94cade78547788da22629a26fe5b24d776fd4f77401572639ca91acaa1c9ddd9`).
- The support link is https://runlumi.app/games/about/ until this game's own page is deployed by the merge.
- **Keys:** project settings added on 2027-01-01 deny agents reading `app-foundry/key-backups`. Nothing from there was used; this repo's own runbook names another key for the App Store, and the Android keystore is not there either.

## Next
Read Apple's answer. With the next version point the support link to the game's page. Google Play from about 2027-01-02, after the older games.
