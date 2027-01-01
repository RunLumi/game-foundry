# Night Train Durak — design brief

Store name **Durak Offline: Night Train**; on the phone **Night Train Durak**; bundle and package `com.streamentry.nighttraindurak`; version 1.0.0, build 1. Idea IR-161 (Durak, throw-in and transfer), rank 77 of the queue. **Demand not validated. Age fit not validated.**

Skills: the packaged `gamedev:*` skills are not installed on the Windows PC this was built on; the repo's briefs and the shared gates were used.

## Brief
- **Player and job.** A person of 40 or older who grew up with Durak (families from Russia, Ukraine, Belarus, the Baltics, Central Asia, Israel and Germany, and their children in the US, Canada and Britain), has nobody at the table right now, and wants a few honest hands offline: no coins, no waiting for a stranger who stops moving, no advertisement over the cards.
- **Search phrase.** "durak offline" (US, en-US); also "durak card game" and, on the Russian and Ukrainian storefronts, "дурак". Search volume: unknown.
- **Desk screen, Apple US, 2027-01-02** (Apple's search API and public review feed; nothing installed or played).

| Rival | US ratings, average | Last update | Public reviews read, of them 1 to 3 stars |
|---|---|---|---|
| [Durak Online card game](https://apps.apple.com/us/app/durak-online-card-game/id891825663) (R-Soft) | 2,853 at 3.03 | 2026-12-04 | 50, 39 (most in Russian, not analysed) |
| [Durak Online 3D](https://apps.apple.com/us/app/durak-online-3d/id1160728947) | 1,144 at 4.59 | 2026-10-20 | 50, 31 |
| [Durak game](https://apps.apple.com/us/app/durak-game/id553843556) (Appscraft) | 745 at 4.59 | 2026-08-14 | 50, 25 |
| [Durak - Card Game](https://apps.apple.com/us/app/durak-card-game/id1479825634) | 78 at 3.76 | 2023-12-22 | 30, 16 |
| [Durak: Classic & Transferable](https://apps.apple.com/us/app/durak-classic-transferable/id6470433382) | 50 at 4.80 | 2025-12-01 | 2, 0 |

Unlike our last puzzle games this field is not empty: six of the first twelve US results for "durak" have more than 300 ratings, and several are updated monthly. Grossing rank, downloads and Google Play: unknown.

- **What comes back in the English low reviews** (read by the agent, 2020 to 2026): coins and purchases ("make you pay more and more", "six games in a row without trump cards" after paying, premium bought three times and taken away again); advertisements that cannot be skipped or that cover the cards; an opponent who simply stops moving when losing; the app no longer opens, or opens only in airplane mode. The Russian reviews were not analysed.
- **Our intended advantage (hypothesis, untested).** (1) No coins, no shop, no advertisements, no account, no other people: the whole game works in airplane mode, and a hand left open resumes where it stopped. (2) **The rules you play by are on the ticket**: throw-in or transfer, who may throw in, the five-card first bout, are each a switch with a drawn example, because every family plays Durak a little differently. (3) **The punched ticket**: a sheet of all 36 cards where every beaten card is punched out, for people who do not want to carry the discard pile in their head; it can be switched off. (4) The other players are given only what a person in their seat has seen, and a test proves it.
- **Where we trail:** ratings and any player evidence; play against people (all large rivals are online); 52-card and 24-card decks, teams, "show a trump to pass", cheating variants; tournaments; iPad layout.
- **Stop condition.** Fewer than 50 first downloads 60 days after going live: do not expand.
- **Standalone or suite.** Nothing in our catalogue has attack and defence in pairs: Rooftop Two climbs with combinations, Crazy Eights matches, the others are trick games. Saving, languages and telemetry share vendored code with our other games, so a 4.3(a) rejection is possible; screens, pages, help, icon and card art are this game's own.
- **Passed over in the queue on 2027-01-02:** 65 Truco and 60 French Tarot (other decks, which need drawn art this PC cannot judge), 67 Poker Squares (a suite candidate, not a new product), 68 Shuffleboard and 73 Bocce (a flick cannot be judged without a phone), 70 American Mahjong (the yearly card is licensed), 71 Spelling Hive and 74 crossword board (no licensed word list in the repo; both sit close to well-known brands), 72 Riichi Mahjong (belongs beside Tile Relay), 75 Okey 101 (arranging a two-row rack by finger cannot be judged without a phone), 76 Syllacrostic (needs hand-written clues).

## Design thesis
**Durak is the game of the long train.** People who know it mostly learned it on a bunk, on a folding table under a window, with tea in a glass holder. Every rival shows a green felt table. Here the table is the compartment's little table, the window above it shows the night going by, and a journey is counted in stations, not coins.

**Signature interaction:** a beaten bout is swept off the table to the right with one stroke and its cards are punched out of the ticket; when the player is not the fool, the train pulls out and the next station lamp lights.

**Unconventional choice:** no score at all. Durak has one loser and no winner, so the game keeps only a route: each hand not lost is a station further. Losing costs nothing but a cup of tea for the carriage (a small drawn glass on the table), never a station.

**Recognisable with name and color hidden:** a window strip with telegraph poles passing, a folding table with a rounded metal rim, tea glasses in holders for the other players, the deck lying across its face-up trump card, a paper ticket with punched holes.

## Rules as built
After [pagat.com, Durak](https://www.pagat.com/beating/podkidnoy_durak.html) (Podkidnoy and Perevodnoy), read 2027-01-02. Where families differ, the documented choice is below and the help says it.

- **Deck and deal.** 36 cards, six to ace in four suits. Two, three or four players (the person and one to three computer players). Six cards each. The next card is turned up: its suit is trump. It lies under the deck and is drawn last.
- **Who begins.** In the first hand of a journey, whoever holds the lowest trump; if nobody holds a trump, the player after the dealer. In every later hand the player on the fool's right attacks the fool. After a draw the lowest trump begins again.
- **Attack.** The attacker leads one card. The defender is the next player clockwise who still has cards.
- **Beating.** A card is beaten by a higher card of its suit or by any trump; a trump only by a higher trump.
- **Throwing in.** When every card on the table is beaten, the attackers may add a card of a rank that already lies on the table (attack or defence cards). Order: the leading attacker first, then the other players clockwise from the defender's left. With the switch "only neighbours throw in" only the defender's two neighbours may. Whoever throws in, the defender answers, and the round of offers begins again with the leading attacker.
- **Limit.** A bout has at most six attack cards, never more than the defender held when the bout began, and in the first bout of a hand at most five (switch "first bout five cards", on by default). "The first bout" is the first bout of the hand whatever its end: if it is taken, the bout after it already allows six. (Some families keep five until the first bout is beaten; not here.) The help says it the same way, and leaves the five out when the switch is off.
- **Beaten.** When every card is beaten and nobody adds another, the bout is swept to the discard pile and the defender attacks next.
- **Taking.** The defender may take instead of beating, at any time in their turn. The attackers may then still add cards of ranks on the table, up to the limit and never more unbeaten cards than the defender holds; then the defender picks up everything and loses the turn: the player after the defender attacks.
- **Transfer (switch, off by default; "Perevodnoy").** Before beating any card of the bout, the defender may lay a card of the same rank beside the attack cards and pass the whole attack to the next player, if that player holds at least as many cards as then lie on the table. The one who transferred becomes the leading attacker. Showing a trump without laying it is not offered.
- **Drawing.** After a bout everybody draws up to six while the deck lasts: the attacker who led the bout first, then the others clockwise, the defender last.
- **Going out.** When the deck is gone, a player without cards is out of the hand. The last player holding cards is the fool. If the last cards leave nobody holding any, the hand is a draw.
- **Epaulettes.** If the hand ends with the fool picking up (or being left with) sixes as the very last attack cards, the fool "gets epaulettes": a drawn pair of sixes on the shoulders in the result. It changes nothing else.

## The other players
`scripts/ai.gd`, pure and synchronous. It is handed `Rules.view(state, seat)`: its own hand, how many cards each other player holds, the table, the discard pile, the trump card, the size of the deck and the cards everybody saw an opponent pick up. It never sees the state itself. `tests/test_ai.gd` builds pairs of deals that look the same from one seat and differ in the hidden cards, and demands the same move.

- **Gentle:** plays the lowest card that is legal, keeps no memory, throws in whatever fits, takes only when it must.
- **Steady:** values cards (trumps and high cards are worth keeping, pairs are worth keeping for throwing in), avoids spending trumps early, takes a cheap bout instead of burning a high trump while the deck lasts.
- **Sharp:** steady, plus it counts: which cards are gone, which an opponent was seen to pick up. Once the deck is empty in a two-player hand it knows the other hand exactly (as a person who counted would) and searches the endgame within a budget of 6,000 positions. Where that search gives nothing, and always with three or four players, it plays the hand out in its head once the deck is gone (`scripts/rollout.gd`): the unseen cards are dealt at random to the other hands (a card seen picked up stays where it went), every candidate move is played in each such deal and the hand is finished by plain steady-like players; the steady move is kept unless another left this seat the fool in clearly fewer deals (12 % of them). Who is nearly out, what the defender can probably not beat and whom a thrown-in card feeds all weigh in through the playouts; no rule is written for each. Budget: 3,600 steps of play per move, at least 6 and at most 40 deals. **Not used:** which suits a defender failed to beat earlier (the view carries pick-ups, not the history of bouts), and nothing is played out while the deck lasts.
- **Measured, not claimed:** `tools/measure.gd` plays paired deals (the same shuffle twice, one seat at the higher level or at the lower, everybody else at the lower) and prints how often that seat is the fool; the README states the real numbers.

## The hint
Lifts the card the sharp player would play and gives one sentence. Every sentence is checked before it is given: `Ai.hint` tries the reasons for that kind of move in a fixed order and gives the first whose whole sentence is true for what the player has seen ("Lowest card that beats it.", "Your lowest card that is not a trump.", "Nobody has a higher card of that suit left." only for an attack that no unseen card, trump included, can beat; "Keeps your trumps for later." only for passing when nothing but trumps could be added; "Taking is cheaper than spending a high trump." only when everything can be beaten and only with the queen of trumps or higher). When none is true the sentence is the one that always is: "What a sharp player would do here." (about 3 % of hints, mostly moves found by playing the hand out). `tests/test_ai.gd` checks every sentence of 21,000 hints against the whole state, hidden cards included, and `tests/test_words.gd` the wording.

## First 30 seconds
Straight into a two-player hand, seed fixed so the first bout can be beaten. Coach in three steps that advance on the real actions: "You attack. Play a low card." / "They attack. Beat it with a higher card of the suit, or a trump." / "Nothing more to add? Sweep the table." No splash, no name entry, no choice of rules before the first card.

## Layout (375x600 to 430x932; smaller phones show the 375 layout scaled)
1. **Window strip** (top, about 15 % of the height): night landscape drawn in code, telegraph poles and far lights drifting left; still with Reduce motion. On it: the route as small station lamps (lit = reached), "?" round button and the menu button (a ticket icon).
2. **The other players**: one to three tea glasses in holders along the far edge of the table, each with a fan of card backs and the count as a number; the glass of whoever is attacked wears a small shield mark, the attacker a sword mark (shape, not only color).
3. **The table**: up to six places in two rows of three; a defence card lies slanted over its attack card. Left edge: the deck lying across the trump card, with the number left; when the deck is gone the trump suit stays there as a large pip. Right edge: the discard pile, which opens the punched ticket. On a tall screen the deck and the pile move into a row above the places, so the cards in play can be larger.
4. **One status line**, two lines reserved.
5. **The hand**: fanned, sorted by suit with trumps last and set apart by a gap; cards that may be played now stand a little higher, the others are dimmed but still readable. A second and a third row begin as soon as one row could not show 44 px of every card (on a 375 px layout: one row up to 8 cards, two up to 16, three up to 24); in several rows nothing is raised, so every index and suit mark stays in sight.
6. **One main button** whose meaning follows the moment ("Take", "Beaten", "Pass") plus two small round buttons: hint and undo-free "last bout" (shows the last swept bout again). There is no undo: cards seen cannot be unseen.

Pages (each its own drawing, not a shared sheet template): **Ticket** (menu: rules switches with drawn examples, number of players, level, display and sound, languages, statistics, privacy), **Punched ticket** (the 36 cards), **Conductor's card** (help: three drawn steps, key to every mark, "Why?" for the last hint), **Arrival** (end of hand: who is the fool, epaulettes, station reached, and "how the deck lay": the order of the whole deck, so anyone can check the deal).

## Identity
- **Palette "compartment at night"** (tokens in `scripts/palette.gd`, contrast measured by `test_contrast`): night blue-black window `#10182B`, lamp amber `#F2B45A`, table laminate cream `#E9DFC8`, metal rim `#8C949C`, seat leather oxblood `#6E2A2A`, ticket paper `#F5EFD9`, ink `#1E2430`, signal green `#2E7D5B`, signal red `#B5382E`. Cards: warm white, two-color inks with an optional four-color deck; high-contrast mode strengthens all of them.
- **Type:** one condensed display family for titles and card indices that recalls timetable lettering, one humanist sans for text; both OFL, copied from fonts already in this repo with their licences, and **not the same pairing with the same palette as any other game here** (the builder checks the other games' `palette.gd` and records the choice here). **Chosen 2027-01-02: Oswald (titles, card indices, numbers on the board) with Commissioner (text).** Oswald is in one other game here (This Big, with Sofia Sans); Commissioner is in more than a dozen, never beside Oswald. Chinese uses bundled Noto Sans SC/TC subsets (`fonts/NotoSans*-Train.ttf`); Arabic, Hebrew, Devanagari, Thai, Japanese and Korean come from the device's fonts through explicit fallbacks.
- **Cards.** Drawn in code at the size shown: index in two corners, the usual pip patterns for 6 to 10, a large ace, a patterned back (a woven seat-cloth check). **Court cards are this game's own figures, drawn as mirrored half-figures in flat shapes: the Jack is the tea boy with a glass in its holder, the Queen the conductor with a lantern, the King the stationmaster with a signal disc**; the suit changes coat color and the object's detail. No face of a commercial deck is copied.
- **Icon.** A tea glass in its metal holder on the folding table with one card leaning against it (the six of hearts), window night behind. No text. `art/make_icon.py` (Pillow) writes `icon.png`, `icon_fg.png`, `icon_bg.png`.
- **Sound and haptics** from the kit's six sounds; a soft double click for the punch; all can be switched off.
- **Motion:** card travel 160 ms, sweep 260 ms, window drift constant and slow; Reduce motion stops the window and replaces travel by a fade.

## Copy voice
The conductor: dry, brief, kind, never in a hurry. "Tea is on you." / "Beaten. Your lead." No exclamation marks, no coins, nothing about brains or age.

## Return nudges
On the device only, after permission asked at the first hand that was not lost, with "Not now". Two kinds, each its own switch on the Ticket, each with a bank of at least 20 hand-written lines that rotate:
1. **Unfinished hand** (real state: a hand was left open): "Your cards are still on the little table. Spades are trump."
2. **Next station** (real state: the route, the last fool): "The samovar is hot again. Four stations behind you."
Caps: one a day, three a week, quiet hours 21:00 to 09:00, pause after two ignored, never during a session. `tests/test_nudge_rules.gd` simulates 30 days. What is unusual: the message names the trump suit or the station the player is really at, so it can only have come from their own table.

## Review prompt
The shared review gate: after three finished hands on three different days, at the Arrival page when the player is idle, at most once per version and once in 120 days.

## Not doing
Online play, coins, shop, advertisements, accounts, chat, leaderboards, 52- or 24-card decks, teams, cheating variants, real railway names or liveries, any competitor's name in copy or keywords.

## Known limits
Filled in by the builder and the reviewer.

**Screens (builder of the presentation, 2027-01-02).** Checked only with headless tests and windowed captures on a Windows PC. Not checked: any phone or tablet, a notch's safe area on a real device, a screen reader, sound and vibration, frame rate, and how the cards feel under a thumb.
- **Return nudges are not sent by this build.** There is no native notification bridge in it (`Engine.has_singleton("LocalNotifications")` is false), so nothing is scheduled, the permission question is not asked and the Ticket does not show the section "Notes from the conductor" at all; the button on the Conductor's card then reads "Ticket: rules and settings". A build with the bridge shows all three (`test_help_sheet` checks both). The 44 lines were written by the building agent and have not been read by a person, which AGENTS.md asks for before any is sent.
- **35 languages are machine drafts** (Claude, 2027-01-02), in the game and in the store listings; no native speaker has read them. Right-to-left languages: the pages follow the engine's direction, the play screen is not mirrored, and the reviewer saw Arabic fall back to a smaller system font (Hebrew, Hindi and Thai were not looked at).
- **Arabic, Hebrew, Hindi, Japanese, Korean and Thai use the device's fonts.** Where a device has none for the script, the game shows English and keeps the choice saved. Seen only on the CI machine (Hindi, Japanese); phones ship these fonts, but none was tried.
- **The statistics switch** is placed by the telemetry kit under High contrast and only in a build that carries the settings file; this build has none, so the switch has not been seen or tested here. The review request goes through the vendored bridge and does nothing on a desktop; not tried on a device.
- **A hand of more than 24 cards** stays in three rows and its cards then show less than 44 px each (about 39 px at 25 cards). The table keeps full card faces of 44 px or more at every supported size: under a large hand on a small screen the window strip, the glasses and the status band get lower instead (`test_fit`, 6 to 25 cards at four sizes).
- **The window is stretched from a layout 375 px wide** (project setting), so a 414 x 896 phone shows the 375 x 811 layout enlarged by 1.1. `test_fit` therefore measures in those 375 px; the captures of `qa_shot.gd` lay out at the full 414 or 430 px, which a phone does not do.
- **Differently from "First 30 seconds":** each coach line is shown in the status line when its moment comes (lead, defend, sweep), so the three can be learned in any order; "Got it" ends all three.
- **Not in the brief:** the other players are called by berth numbers (12, 7, 23), on a small plate by their cards and in the status line.
- **The hint** puts its one sentence on the status line, as this brief says; AGENTS.md would rather keep the sentence one tap away. "Why?" on the Conductor's card repeats it with the cards.
- **On a tall screen the deck and the pile lie in a row above the six places**, so the places can use the whole width (table cards 65 px of the 375 px layout at 375 x 811, 52 px side by side at 375 x 667). With only one or two pairs played the lower half of a tall table is still empty. Wider screens and tablets get a centred 460-wide column, nothing designed for them.
- **Court cards** were redrawn for small sizes (larger heads, one large object each); judged in `tools/card_sheet.gd` captures at 60 and 90 px and in play captures by the building agent only, not by a person.
- **The sheet "How the deck lay"** and the punched ticket draw their 36 small cards as rank over one suit mark; they are reference sheets, not cards in play.
- **Card pictures are not compared pixel by pixel** in tests (a headless run has no renderer); `test_cards` checks ranks, suits, pip counts, names and that every drawing runs, and the faces were looked at in captures.
- **No undo** (deliberate, see Layout), although AGENTS.md asks for undo everywhere.
- **Speed:** measured alone on the build PC (a desktop); see the README's table for the slowest Sharp move. No phone was used, and a phone is slower.
- **A computer player that adds nothing** is not played back as a moment of its own (it used to be a blank wait of half a second).
- **Sharp plays as Steady while the deck lasts**; it thinks ahead only once the deck is empty (see README for the measured difference). It does not use which suits a defender failed to beat.


**Independent review (fresh context, own referee, 2027-01-02).** Rules: no disagreement in 24,000 hands (3,060,381 moves). Hidden information: clean over 94,684 decisions. Scene: no wedge in 75,613 actions and 2,140 hostile save files. Its verdict was "not ready to propose". Fixed afterwards, with tests: glasses after changing the number of players; hint sentences that were untrue (922 of 68,722, now 0 of 21,000 in `test_ai`); Sharp no stronger than Steady with three and four players; a settings section for notes this build cannot send; table cards under 44 px and court cards hard to tell apart; an empty table on tall phones; hand strips under 44 px; a clipped mark with four players; missing spoken names; a wrong refusal reason; blank waits; a one-tap reset; a help line that ignored a switch. **The fixes were not reviewed again.**

**Not passed, recorded as release gates.**
- **Not shown to be better than the strongest rivals.** Durak Online 3D (1,144 US ratings at 4.59) and Durak game (745 at 4.59) offer online play and, by their listings, 24- and 52-card decks; this game has neither. Our lead is narrow and unproven: no coins, ads or account, rules as switches, the punched ticket, players limited to their seat's view. Nothing was installed or played for comparison.
- **Distinctness (Apple 4.3(a)).** The reviewer measured 17.0 % of this game's own script lines as identical to one of five sibling games (8.9 % of lines of 25 characters or more; `i18n.gd` 95 %, `page.gd` 24 %, `main.gd` 13 %) and judged screens, icon, menu and help not to be the same template. Apple has cited 4.3(a) for three of this account's games since 2026-12-31; whether a fourth card game from it is read as spam is the owner's call, not ours.
