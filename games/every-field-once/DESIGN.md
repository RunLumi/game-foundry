# Every Field Once — design brief

Store name **Every Field Once: Road Puzzle**; bundle and package `com.streamentry.everyfieldonce`; version 1.0.0, build 1. Idea IR-113 (Country Road), rank 69 of the queue. **Demand not validated. Age fit not validated.**

Skills: none of the packaged game skills was loaded for this build; the repo's briefs and the shared gates were used.

## Brief
- **Player and job.** An adult of 40 or older who does pencil logic puzzles (Slitherlink, Masyu, the loop puzzles in a Nikoli book) and wants a loop puzzle on the phone that can be reasoned out, with no advertisement, no three-mistakes rule and no timer.
- **Search phrase.** "loop logic puzzle" (US, en-US); second "country road puzzle". Search volume: unknown.
- **Desk screen, Apple US, 2027-01-01** (Apple's public search API; nothing installed or played). "country road puzzle" returns traffic and jigsaw games and **no app with these rules**: nobody serves the phrase, which most likely also means almost nobody types it. The rivals are therefore the other loop puzzles an enthusiast would take instead.

| Rival | Ratings, average | What its listing or record says |
|---|---|---|
| [Slitherlink: Loop the Snake](https://apps.apple.com/us/app/slitherlink-loop-the-snake/id605918324) (Conceptis, 5.5, 2026-11-19) | 482 at 4.8 | the leader for loop logic; free with paid packs |
| [Connect Tracks: Logic Puzzle](https://apps.apple.com/us/app/connect-tracks-logic-puzzle/id6793115010) (Oakever, 1.12.0, 2026-12-04) | 1,999 at 4.7 | train tracks with row and column counts; "only 3 mistakes"; ads ("non-intrusive ads" in its own words) |
| [Train Tracks Puzzle](https://apps.apple.com/us/app/train-tracks-puzzle/id6746467206) (1.3, 2026-04-08) | 380 at 4.9 | train tracks |
| [Simon Tatham's Puzzles](https://apps.apple.com/us/app/simon-tathams-puzzles/id622220631) (1.3.2, 2020-09-21) | 252 at 4.8 | the free collection with Loopy, Pearl and Tracks; generated boards without end; not updated since 2020 |
| [Masyu Classic](https://apps.apple.com/us/app/masyu-classic/id6744591087) (3.0.0, 2026-12-29) | 11 at 4.9 | Masyu |

All free to download. Grossing rank, downloads and prices inside the apps: unknown. **Low reviews were not read in this run, so no recurring complaint is established**; the only complaint-like fact observed is in a rival's own listing (a limit of three mistakes, and ads).
- **Missed by this brief, found by the independent review (2027-01-02):** Andrea Sabbatini's "100 Logic Games" series (703, 232, 87 and 52 ratings), each with about a hundred puzzle types, some loop puzzles among them. Its listings do not name every type, so it may hold these rules under another name. In 18 searches (683 apps) no app names Country Road in its title or description; that is not proof that none has it.
- **Our measurable advantage (hypothesis, untested).** (1) No app found on the US App Store that names the Country Road rules (searches of 2027-01-01 and 2027-01-02). (2) Every one of the 180 boards has exactly one road and is reached by reasoning, which the build proves again in its tests (most boards from the third parish on need a supposition: suppose a stretch, reach a contradiction, conclude the opposite); the hint gives the next stretch **with the reason it must be there**, taken from the same reasoning. (3) No mistake limit, no timer, no ads or purchases, every board open, 36 languages, Larger text and high contrast.
- **Where we trail.** Conceptis and Simon Tatham's collection have far more boards and bigger grids; ours end at 7 by 8. No daily board, phone layout only. A rule set that needs four sentences is harder to start than Slitherlink's one. No ratings, installs or player evidence of any kind. **Not shown to be better than the strongest rival**: for a player who wants any loop puzzle, Conceptis is the safer choice; we are better only for someone who wants this rule set, and nobody has been observed wanting it.
- **Stop condition.** Fewer than 30 first downloads 30 days after going live on a store: do not expand it.
- **Standalone or suite.** Loop Lantern (Slitherlink, a prototype that was never released) is the nearest sibling: the same kind of answer, different clues and a different way to play (it picks sides of a square with four buttons; here a finger draws the road). Still House (Heyawake) also has rooms with numbers, but there squares are shaded and nothing is drawn. If Loop Lantern is ever released, the two belong in one loop-puzzle app; that decision is the owner's. It shares the kits (display, feedback, telemetry, review, languages) with our other games. **Distinctness, first version: not passed.** Measured by the first independent review: 39 % of this game's own script lines are identical to Goodnight Row (68 % with the kits; the pages file 92 %, saving 74 %, the play screen's layout file 58 %) and 32 % to each of Still House, Half Turn and Wake the Cat; rules 13 %, the map 10 %. Its judgement: map, colours, type and icon are this game's own, but the top strip, the foot with three buttons, the menu, the list of thirty thumbnails per group and the help page follow Goodnight Row's plan, and a store reviewer would read the two as one template. The screens named there were therefore designed again on 2027-01-02 (Layout, below); the second review's result is in the run log.
- **Passed over in the queue on 2027-01-01:** 65 Truco (needs a Spanish deck with drawn court cards, which this PC cannot make), 67 Poker Squares (a suite candidate, not a new product), 68 Shuffleboard (a slide cannot be judged without a phone). Earlier ranks: see the briefs of the games before this one.

## Design thesis
**A parish seen from the air.** Rivals show a white grid with numbers. This is a patchwork of fields with hedges between them, and the player lays the one lane that calls at every field once and comes home.

**Signature moment:** the lane closes and a small cart drives once round it; each field it passes brightens in turn.

**Unconventional choice:** there are no grid lines. A square is shown only by a faint post at its middle; the crops and hedges give the structure, so the two things the rules are about (fields and the road) are the only things drawn.

**Recognisable with name and colour hidden:** irregular fields filled with different hatchings (furrows, stubble rows, orchard dots, plain pasture), thick hedges, a pale lane with round corners, a milestone with a number in some fields.

## Rules as built (`scripts/rules.gd`)
1. One closed road through the middles of squares; it never forks or crosses itself.
2. The road enters and leaves every field exactly once.
3. A field's number is how many of its squares the road passes through. A field without a number: any count, at least one.
4. Two squares that face each other across a hedge may not both be left empty.

The board is done when the road keeps all four; it is checked against the rules, not against a stored answer.

## Play
- **Drag** from a square to the next to lay a stretch; drag on. Dragging along a laid stretch lifts it (so a drag that starts on a laid stretch to carry the road on lifts that stretch first; nobody has tried this on a phone). **Tap** a laid stretch to lift it. For players who do not drag, and for keys and screen readers: choose a square, then a square beside it, and the stretch between them is laid or lifted.
- Nothing is refused. A fork, a field entered twice, a number passed, or a ring closed too early is **shown** on the board (a fork: a broken ring round its square; a field: a broken line along its hedge; a ring: diamonds on its squares; all pulse once and stay; never colour alone) and said in the status line. When the whole road is one closed ring and still not the answer, the line says which rule it breaks (a field missed, a milestone not reached, two empty squares facing). An unfinished road is not a mistake.
- A field whose number is reached shows a tick on its milestone. A hedge with two empty squares facing is not marked while the road is unfinished (most hedges look like that at the start).
- Undo (300 steps), start again (can be undone while the road is unfinished; not on a finished road), hint.
- **Hint.** First press: the next stretch is outlined and the status line says why, from the reasoning in `rules.gd`. Second press: it is laid, and the board then counts as done with help. A stretch of the player's that is not part of the road is pointed at first. Where the reasoning needed a supposition, the sentence says so ("Without this stretch the road cannot be finished"). If the player's road is one the reasoning cannot go on from, the hint gives a stretch and claims no reason.

## Boards
180, thirty in each of six parishes: Low Meadow (4 by 4), Orchard End (5 by 5), Mill Bottom (5 by 6), Long Furlong (6 by 6), High Common (6 by 7), Far Acres (7 by 8). `tools/make_fields.py` draws a ring as the outline of a patch of the grid, cuts it into stretches that become fields, gives every patch of empty squares whole to a field beside it, and takes numbers away while the board still falls to reasoning. The first two parishes need only direct steps; from the third on a board may need up to 1, 2, 4 and 6 suppositions (suppose a stretch, reach a contradiction, conclude the opposite). All boards are open from the start.

## Layout (phone, portrait)
Changed on 2027-01-02, because the first version followed Goodnight Row's plan (see Standalone or suite).

- **The land fills the screen.** Round the played map lies paler country with slanting hedges and the one thing the parish is known by: pond, apple trees, water mill, long barn, standing stone, wind pump. It is only a picture, paler than the map, without posts or milestones, and absent in High contrast.
- **Top:** a scale bar like the one on a survey map, one length per field, filled as fields are called at; and "?". No title, no menu button.
- **Lower edge:** the title block of a map sheet: one sentence, then the name of the map (it opens all field maps) beside one ruler of three tools (undo, hint, start again); when the road is finished, the name, start again and "Next field map".
- **Three sheets with tabs instead of a menu:** all field maps, how to play, settings. The name opens the first, "?" the second; settings are two taps from play.
- **All field maps** is a lane through six parishes. Thirty plots stand along it, five to a row, there and back; the piece of lane that leads to a plot is pegged out until that plot's road is finished, then it is laid in chalk.
- **How to play** is one large piece of land with five milestones under it: pressing one changes the land and the one sentence. The key is a board of seventeen signs; the pressed one is named. Never a wall of text.
- **Settings** is a ledger: ruled lines with a box to tick, and the three lights as pictures of the same land.

## Look
- **Type:** chosen by the builder so that no other game in the repo has the same pair; both SIL OFL; recorded in the README.
- **Palette (day):** pasture, barley, plough brown, orchard green, hedge dark green, lane chalk white with a dark edge, ink. **Night:** the same land under a moon, lane still the lightest thing. **High contrast:** fields plain, patterns kept, hedges black (or white at night), lane with a double edge. Every field type differs by pattern, not only colour.
- **Motion:** a stretch draws itself in 120 ms; the cart takes about 1.2 s; reduced motion: no cart, fields brighten at once.
- **Sound:** the shared kit's tap, place, error, solve; can be switched off.
- **Copy voice:** a parish clerk's notebook. Dry, exact, kind. "Long Furlong is called at twice." "Every field once. Home."

## Return nudges
Triggered only by real state: a road left unfinished (named by parish and number), or a parish with one board left. Voice as above. Fields have no names, so a line names the parish and the map number. At least 20 lines per type, written by hand in English; translations are machine drafts, native review pending. Caps, quiet hours and consent are the kit's (`nudge_scheduler.gd`). The store builds have no native notification bridge yet, so nothing is asked or sent and the menu shows no nudge switch; the rules and the lines are tested all the same.

## Known limits
See the run log `docs/game-improve-runs/20270101-2350-every-field-once.md`.
