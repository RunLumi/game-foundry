# Chalk Sixty-Six: design

Store name **Chalk Sixty-Six: Schnapsen**; on the phone **Chalk Sixty-Six**; `com.streamentry.chalksixtysix`; 1.0.0 (1). Queue rank 90, idea IR-170. Godot 4.7.2, GDScript, portrait phone first, tablet supported. The agreement between the agents that built it is [docs/CONTRACT.md](docs/CONTRACT.md); the rules as built and their sources are [docs/RULES-NOTES.md](docs/RULES-NOTES.md).

Store pictures are five of the eight states listed under Screenshot story (the tally, rule card and larger-text pictures were dropped on 2027-01-02, when the build was signed on the Mac and sent to Apple).

**Demand not validated. Age fit not validated. Nothing here was run on a phone or a tablet:** everything was measured and looked at on a Windows desktop (headless tests and windowed captures).

## Brief (read 2027-01-02, Apple's public search and review feeds, Austrian storefront)

- **Player:** an adult 40+ in Austria, southern Germany or the neighbouring countries who knows Schnapsen from the table and wants a quick hand against the computer. Age fit: unknown.
- **Job:** play a Bummerl (a game to 7) against a computer that plays properly, and trust the cards.
- **Search phrase:** "schnapsen" (Austrian storefront, German). US demand for "sixty six card game" looks small: the leader there has 142 ratings.
- **Rivals (Austrian App Store, 2027-01-02):**

| Rival | Maker | Ratings | Stars | Updated | Link |
| --- | --- | --- | --- | --- | --- |
| Schnopsn - Online Schnapsen | DonkeyCat GmbH | 14,802 | 4.78 | 2026-12-30 | https://apps.apple.com/at/app/id438673649 |
| Schnopsn Cash - Live Schnapsen | schnopsn.com GmbH | 2,241 | 4.55 | 2026-12-16 | https://apps.apple.com/at/app/id1548924371 |
| Schnapsen App | Christian Sokop | 168 | 3.22 | 2026-05-18 | https://apps.apple.com/at/app/id716537046 |
| Bauernschnopsn Viererschnapsen (four players) | DonkeyCat GmbH | 384 | 4.9 | | https://apps.apple.com/at/app/id6801564997 |
| Schnapsen 66 Online | Cherrytap e.U. | 4 | | | https://apps.apple.com/at/app/id6670622859 |

- **Recurring complaint:** distrust of the deal. Of the 150 newest Austrian reviews of the leader, 119 have three stars or fewer, and most of those read say the cards are not dealt at random; the same in 76 of 111 for Schnopsn Cash. Older reviews of Schnapsen App say marriages were not counted, the trump exchange and closing did not work, and ads were aggressive. Sample: only the newest reviews, one storefront, one reading. Whether the rivals' deals are in fact unfair is unknown, and this game never says so.
- **Our advantage (corrected 2027-01-02 after the independent review; a hypothesis until checked against the rivals in play).** The first version claimed that no rival shows the pack. The review read 31 listings that day and found related things: schnapsen.at shows a shuffle fingerprint before the first card with a published algorithm; another rival shows a shuffle number after each game; one has a luck meter; several say the computer sees only its own cards; and three sibling games (Gin Rummy Table, Prop and Cop, Rooftop Two) have an "Is the deal fair?" tally. What the review left standing, and all this game claims:
  1. **The whole pack laid out in shuffle order, each card with where it went.** Not found in the 31 listings.
  2. **A per-side tally of dealt trump aces and marriages** (and royal marriages and card points in the first five cards). Not found in the 31 listings. It shows numbers; it never says "fair".
  3. **Behind, then level, never ahead: verifiability.** schnapsen.at's published, checkable fingerprint was stronger than what this game had. This build adds a fingerprint of its own, shown before the first card, kept on the slate, shown again on the opened pack, with the shuffle and the format published (README.md, the "?" sheet). Not compared in play.
  4. **A computer that sees only its own seat** (a tested property) and plays the end exactly once the talon is gone.
  5. No coins, no ads, no account; every rule switch free.
- **Where we lose:** no online play, no tournaments, no German-suited cards, no four-player game.
- **Stop condition:** under 30 installs after 60 days on the store, or Apple or Google calling it repetitive: no further work, and the deal record moves into an existing card game as a feature.
- **Not done for this brief:** no rival was installed and played side by side; taps and seconds to the first move against a rival were not measured.

**Queue ranks passed over before rank 90:** 78 curling, 83 snooker, 88 air hockey: their feel cannot be judged without a phone. 79 proverb restorer: overlaps Vowel Garden, Phrasebridge and Phraseframe and needs checked sayings. 80: closed by the owner. 81: a timed conveyor, against the no-timer rule. 82, 85, 87: suite candidates. 84: dictionary rights, and overlap with Word Square Studio. 86: too little content. 89: facts nobody here can check.

## Identity: a slate and chalk

In a tavern the score of a Bummerl is chalked on a slate. That slate is the home of the game.

- **Visual reference:** a school slate in a beech frame with brass corners, leaning on a tavern table; a printed French-suited pack; chalk numbers counted down from 7 with the old number struck through.
- **Screen hierarchy.** Three things lie over one another and nothing else exists: the **table** (always there: beech planks from above, all twenty cards on it as objects that travel), the **slate** (set down over the table from above for the score, who sits across, the house rules, a hand's result, the opened pack, the tally, settings and languages: one slate wiped and written again), and the **rule card** (the "?" sheet, a printed card laid on the table). There is no menu tree and no page stack.
- **Signature interaction: closing the talon.** The player drags the trump card onto the pack (or taps it, or the close chip, and answers one question). The card turns face down and lies across the pack, a chime sounds, and a red chalk line appears under the closer's name on the slate's edge.
- **Second signature: the pack opens.** After a hand the twenty cards lie in one row, place 1 to place 20, and each slides to where it went: your five, their five, then the card turned up followed by the talon in the order it was drawn, with who got each. Each card keeps its place number. Five cards to a row, so all twenty fit one phone screen (checked at 375 x 812 and 430 x 932 by `tests/test_capture_states.gd`; the cards shrink if the page would be taller). Under them stand the fingerprint and the shuffle number.
- **The sealed pack's fingerprint.** Before any card of a hand is shown, the squared pack lies face down for half a second with "Pack sealed: 43e14767." in the note; the line stays until the first move, the slate shows the same eight characters for the whole hand, and the opened pack shows them again. They are the start of SHA-256 over the shuffle number and the twenty card numbers (README.md has the recipe; `tools/check_pack.py` recomputes both without the game).
- **The unconventional choice:** all twenty cards are on the table the whole time. A card is never spawned or deleted: the same node goes from the talon to a hand, to the trick, to a pile. The picture on the screen is the hand's state and cannot drift from it, and the player sees the pack shrink and the piles grow as on a real table. It serves the job "trust the cards".
- **Who sits across changes with the deal.** Choosing another computer player in the middle of a hand leaves the one who began it at the table; the slate says "Franz sits down with the next deal." (changed 2027-01-02: it used to rename the player at once).
- **Hidden information stays hidden.** The other hand and the talon are face down, and their screen-reader name is "Face-down card". A card of the other side that the player has seen (a marriage partner, the trump card taken for the jack) is turned face up in their hand: it is public knowledge and spares the player's memory.

## Palette (tokens in `scripts/chalk.gd`; ratios are WCAG, computed 2027-01-02, and checked by `tests/test_contrast.gd`)

| Token | Hex | Used for | On | Ratio |
| --- | --- | --- | --- | --- |
| `CHALK` | #F5F2E9 | all writing on slate | `SLATE` #24312D | 12.09 |
| `CHALK` | | writing on a wiped patch (buttons, switch rows) | `SLATE_RAISED` #31413C | 9.61 |
| `CHALK_SOFT` | #CDD4CA | secondary writing | `SLATE` / `SLATE_RAISED` | 8.93 / 7.10 |
| `RED_CHALK` | #F4A396 | the closer's line | `SLATE` | 6.78 |
| `BRASS` | #E0BC68 | headings, the turn dot, ticks, rings | `SLATE` | 7.45 |
| `BRASS_INK` | #241A05 | writing on the main (brass) button | `BRASS` | 9.44 |
| `WOOD_INK` | #2A1C0E | the note on the table | `BEECH` #DDBE90 | 9.32 |
| `CHALK` | | chips and the hint button on the table | dark wood #4A2F18 | 10.96 |
| `PAPER_INK` | #1C1B1F | black suits, the rule card's text | `PAPER` #FBF7EC | 16.00 |
| `CARD_RED` | #B3261E | hearts, diamonds | `PAPER` | 6.11 |
| `CARD_BLUE` | #1B4FA3 | diamonds, four-colour deck | `PAPER` | 7.28 |
| `CARD_GREEN` | #1C6B3C | clubs, four-colour deck | `PAPER` | 6.10 |
| `CARD_BACK_LINE` | #DCE9E2 | the back's lattice | `CARD_BACK` #2F5E55 | 5.89 |
| `FRAME` | #8A5A33 | the slate's frame (no text on it) | | |

No state is shown by colour alone: the turn is a dot under a number, the closer a line under a name, a lifted or hinted card rises and wears a ring, an unplayable card is greyed and the note says why, suits differ by shape. High contrast (the kit's setting) lifts every text pair to 7:1 or more.

## Type

- **Caveat** (bold, 700), a chalk hand: the countdown numbers, names of screens, headings, place numbers, tally figures.
- **Source Sans 3** (450 to 700): everything that is read: the note, buttons, rules, settings, card indices (700).
- Pairing and palette together are used by no other game in this repository (Caveat is in no sibling; checked by listing `games/*/fonts`).
- Sizes: text 18 px, small text 16 px (the floor), titles 34 to 44 px, the slate's numbers 40 px on the table's edge and 64 px on the slate. Larger text multiplies all of it by 1.25.

| Font | File in `fonts/` | Source | Licence | SHA-256 |
| --- | --- | --- | --- | --- |
| Caveat (variable, wght) | `Caveat-Variable.ttf` | https://raw.githubusercontent.com/google/fonts/main/ofl/caveat/Caveat%5Bwght%5D.ttf | SIL OFL 1.1 (`OFL-Caveat.txt`) | 0bdb6b660482d31531b3945849fba5916b3ef8695da7024a9e6b9ee3c4157988 |
| Source Sans 3 (variable, wght) | `SourceSans3-Variable.ttf` | https://raw.githubusercontent.com/google/fonts/main/ofl/sourcesans3/SourceSans3%5Bwght%5D.ttf | SIL OFL 1.1 (`OFL-SourceSans3.txt`) | 042fe2cc0b933e328410d7acbd0aa6a1873dca5aef81875f4bc214b08825c7b9 |

Downloaded 2027-01-02; the originals are kept in `.ssd/fonts/caveat/` and `.ssd/fonts/sourcesans3/`. Caveat covers Latin and Cyrillic, Source Sans 3 Latin, Greek and Cyrillic. Letters the chalk hand lacks come from the sans first, then from the device (`scripts/i18n.gd`). Chinese: subsets of Noto Sans SC and TC (SIL OFL 1.1, github.com/google/fonts; originals SHA-256 `a3041811a78c361b1de50f953c805e0244951c21c5bd412f7232ef0d899af0da` and `864727d210d54f2537bbe23b3a839436c3992af72de9322af5270897246bd44f`) built by `tools/make_cjk_fonts.py`; build them again after any change to the Chinese texts. Arabic, Hebrew, Hindi, Japanese, Korean and Thai come from the device's fonts; a device without one shows English and keeps the choice.

## The cards (`scripts/deck_art.gd`, `scripts/card.gd`)

The kit's `card_face.gd` draws no court figures, so the deck is this game's own drawing: twenty faces and one back, by code, at the device's own resolution.

- Index in two corners (Source Sans 3 bold, 27 % of the card's width: 20 px and more in the hand), a suit pip under it.
- The ace: one large pip. The ten: ten pips, four and four down the sides and two on the middle line, the lower ones turned.
- The courts: a framed panel with a half figure mirrored about the middle. The jack wears a flat cap with a feather and holds the tavern's piece of chalk; the queen a low crown with three pearls and a flower; the king a tall crown, a beard and a sceptre. Robes are red for the red suits and blue for the black ones; each figure carries its suit. Original drawings, no deck copied.
- The back: a slate-green field with a fine chalk lattice, a frame and a lozenge; rounded corners and a thin edge on every card.
- Four-colour option: diamonds blue, clubs green.
- Every card is a real button with its name ("Queen of spades"); a face-down card is "Face-down card".
- In the fan, cards overlap left under right so the top-left index always shows; `tests/test_card_deck.gd` checks the free width against the index and that all indices lie inside the safe frame.

## Layout of the play screen (canvas 375 wide; the column is at most 460 wide and centred)

Top to bottom: the slate's edge (slate button, "You" and your number, the trump suit as its own shape on a paper disc, their number and name, the round "?"), the other hand as small backs with tags for marriages they showed, the pack lying across the trump card on the left and the trick in the middle with the two piles on the right, one note (at most three lines), the action row (marriage chips, swap, close, 66; the candle for a hint on the right), and the player's five cards in a shallow fan, 87 px wide at 375.

Changed 2027-01-02 after review: the header used to read "You 7 14 7 Resi", the 14 being card points. The header now holds two names and two numbers only. The card points are chalked on a small slate disc that lies on the pile of the player's own tricks (spoken name "Your card points: 14"; shown once there is a trick or a marriage to count, and only while the game counts for the player). A second disc lies on the pack with the number of cards left to draw (10, 8, ... 2). The trump mark stays in the header when the trump card is turned over (closed) or drawn (talon used up).

On a short screen (a tablet's 600-high canvas, a phone on its side, larger text) the cards on the table shrink first; the player's own hand keeps its width (80 px or more at 375 wide, checked with larger text on).

Touch: every button is 48 px or more. A tap lifts a card, a second tap or a flick upwards plays it; "Play a card with one tap" is a setting. Only the irreversible specials ask first: closing and calling 66. A marriage takes two deliberate steps (its chip, then the card). The trump jack swap is one tap on its own chip. There is no undo: a card seen cannot be unseen.

Text budget on the play screen (counted by `tests/test_words.gd`): two names, the numbers, one note of at most 14 words, chip labels of one word. Words on screen in the five states counted there: full suite run of 2027-01-02 after the review fixes: first hand with the coach 17, middle of a hand 13 (was 9: the note now names the card led, and two numbers lie on the table), a marriage on offer 8, talon closed 11, the closing question 14. No rival was measured for comparison.

**Playing by ear** (added 2027-01-02). The note is a polite live region (`Control.accessibility_live`, Godot 4.5 and later; checked in 4.7.2). It names the computer's card ("Resi leads: Queen of clubs.", "Resi plays: Ten of clubs.") and the player's own draw ("You draw: King of hearts."); the other side's draw is never named. The trump card ("Trump card: Ace of hearts"), the cards in the trick ("Resi played: Queen of clubs"), and the pack ("The pack: 8 cards left. Trumps: hearts.") take the keyboard focus and are read out. A card in hand says its name, then "trump", "lifted" and "not playable now" where they apply. **Not tried with VoiceOver or TalkBack on a device.**

## Motion (`scripts/table.gd`, `scripts/slate.gd`, `scripts/pack_view.gd`)

| Moment | Motion | Time | Reduce motion |
| --- | --- | --- | --- |
| A new hand | the squared pack lies face down for half a second with its fingerprint in the note, then the cards go to the hands and the trump card turns up | 0.5 s, then 0.26 s | the sealed pack stays 0.6 s, then the hand is laid out at once |
| Lift a card | the card rises 20 px with a brass ring | 0.26 s | jumps |
| Play a card | it travels to the trick, cubic ease out | 0.26 s, then 0.5 s before the reply | jumps; pauses stay |
| Trick complete | both cards stay 0.95 s, then travel to the winner's pile | 0.26 s | jumps; pauses stay |
| Draw | one card each from the pack to the hands, winner first | 0.22 s apart | jumps |
| Marriage, swap, close, 66 | the line in the note and a chime, 1 s | | same |
| Close | the trump card turns over and lies across the pack | 0.26 s | jumps |
| Slate | set down from above | 0.32 s | appears |
| Open the pack | a row of twenty for 0.7 s, then each card slides to its place, 45 ms apart | 0.5 s each | laid out at once |
| Result | the slate comes 0.9 s after the last card; if the "?" sheet was opened in that moment, when the sheet is closed | | 0.4 s |

A tap during any of this jumps to the end first; nothing is ever waited for.

## Audio and touch

The kit's six CC0 clips (`assets/sfx/CREDITS.txt`): tap for a lift, place for a card on the table, page for a swept trick and for the slate, chime for marriage, swap, close, 66 and a hint, error for a refused card, solve for a won hand. Sound and Vibration are separate switches.

## Copy voice

Dry and plain, the way a landlord states a score: "Your lead.", "Resi takes the trick.", "Nobody reached 66. You took the last trick." Never a cheer, never an exclamation mark. The three computer players have names, not grades: Poldi (easy-going), Resi (steady), Franz (sharp). The tally ends with "These are counts, nothing more."

## Help

The round "?" in the header opens the rule card: three drawn steps (beat the card; draw until the pack is gone; reach 66), a key to the sixteen marks the table and slate use, "Rules that decide a hand" (six enforced rules the steps leave out, each with its mark: marriage points wait for a trick; when the jack may be swapped; when one may close and what a failed close costs; the last trick when nobody has gone out; what 1, 2 and 3 game points mean; calling 66 with counting off), "Checking the pack" (the shuffle and the fingerprint, exact enough to recompute), and "Why that hint?" with the engine's own reason for the last hint, the card drawn beside it. The hint itself only marks the move on the table. The first hand has a three-line coach that moves on when the player has played a card, then two tricks, then four (or opened "?").

## Return notes (`scripts/nudges.gd`)

**This build sends no notification.** It has no native notification bridge, so nothing is scheduled, nobody is asked for permission, and the settings show no reminder switches. What is built and tested for a later build:

- Five kinds, each earned by what really lies on the table or stands on the slate when the player leaves: a hand left in the middle with the talon open; a hand left after the talon was closed; a Bummerl just lost; a Bummerl just won; a finished hand whose pack was never opened. A hand being played out after the talon ran out, or a finished hand whose pack was opened, earns nothing.
- What makes it this game's: the slate states what is on the table, dry and as fact, and only the sealed pack gives a reason to look again ("The pack was not opened after the last hand. It still can be.").
- Rewritten 2027-01-02 after review. The first bank carried the Bummerl score in every line and invented people and doings ("The regulars asked ...", "The landlord has walked round ..."). Now no line carries a number (no score, no card points, no count), a mark to fill in, or a person or activity the game does not have; `tests/test_nudge_rules.gd` checks each of these for every line.
- 20 lines for each kind (100 in all), written by the fixing agent. **No person has read them yet**; AGENTS.md requires that before any is sent.
- Caps, quiet hours, pause after two ignored notes, rotation: the vendored scheduler. `tests/test_nudge_rules.gd` runs 30 simulated days.

## Statistics, privacy, review

- Factory telemetry kit, on by default in store builds that carry `telemetry.cfg`; the switch "Share anonymous usage statistics" then appears under Privacy in the settings. A build without the file (this one) sends nothing and shows no switch. The slate's footer follows the same fact (`Telemetry.available()`): "No ads, no account. Plays offline." and, only in a build that sends them, "Sends anonymous usage statistics (you can switch this off)." (changed 2027-01-02: the sentence used to stand in every build). Events: the kit's own, plus `level_start`, `level_complete` (result win or loss), `hint_used`, `tutorial_complete`.
- "Privacy policy" and "Terms of Service" buttons in the settings open the runlumi.app pages.
- The store's review request: asked by the kit's gate only when the result of a finished, saved hand is on the slate.

## Languages

English is the master (`i18n/ui/en.json`; the key is the English text; the count is in README.md). 36 languages are registered, no Vietnamese. The other 35 are machine drafts, native review pending; no native speaker has read them. `tests/test_locales.gd` prints them as PENDING.

## Screenshot story (for the later store agent; captures from the real build only)

1. The table in the middle of a hand (`mid`): "Schnapsen, as at the table".
2. A royal marriage on offer (`marriage40`): the 40 chip.
3. The talon closed (`closed`): the card across the pack, the red line under "You", the trump mark still in the header.
4. The opened pack, all twenty on one screen (`pack_mid`): "Every card, in the order it lay".
5. The tally after many hands (`tally_many`: the Bummerl's own deals plus the 1,000 deals of the seeds 1 to 1000, counted by the real tally).
6. The slate in the middle of a Bummerl (`home_mid`): a score that has moved, chalk dots, "Open the pack".
7. The rule card (`help`).
8. Larger text on the slate (`large_home`).

## Skills

`docs/skills/README.md` names the `gamedev` plugin's skills for this work: `card-game`, `game-ui-ux`, `godot-ui-control`, `game-feel`, `create-game-assets`, `save-systems`, `godot-gdscript-headless-testing`. **None of them is installed in the session that built these screens, and none was read.** The work followed AGENTS.md and the kits' own documents instead.

## Structure (what is this game's own, what is vendored)

Own: `scripts/main.gd`, `table.gd`, `slate.gd`, `rule_card.gd`, `pack_view.gd`, `card.gd`, `deck_art.gd`, `glyph.gd`, `chalk.gd`, `bout.gd`, `ledger.gd`, `words.gd`, `reasons.gd`, `nudges.gd`; every test except `test_apple_net.gd`. Written from the contract, not from a sibling game. Rules agent: `rules.gd`, `deal.gd`, `seat_view.gd`, `ai.gd`, `endgame.gd`, `hint.gd`, `tally.gd` and their four tests. Vendored and never edited here: `scripts/kit/`, `scripts/foundry/`, `scripts/telemetry/`, `addons/`, `assets/sfx/`; `scripts/i18n.gd` is the repo's language loader with this game's font names.
