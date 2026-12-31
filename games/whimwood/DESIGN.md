# Whimwood — design brief

Store name **Whimwood: Wooden Jigsaws**; bundle and package `com.streamentry.whimwood`; version 1.0.0, build 1. Idea IR-043 (gentle jigsaw puzzles, offline), rank 15 of the queue. **Demand not validated. Age fit not validated.**

Skills: none of the packaged game skills was loaded for this build; the repo's presentation and new-title briefs and the shared gates were used.

## Brief
- **Player and job.** An adult of 40 or older who likes real jigsaws, and wants a quiet half hour on a phone: a picture worth looking at, pieces that can be seen and found, no advertisement between two of them.
- **Search phrase.** "wooden jigsaw puzzle" (US, en-US); second "jigsaw puzzles for seniors", "jigsaw no ads". Search volume: unknown.
- **Desk screen, Apple US, 2026-12-31** (Apple's search API and public review feed, US and GB; nothing installed or played):

| Query | First results (ratings, average) |
|---|---|
| wooden jigsaw puzzle | Wood Block Puzzle Games (429,257), Jigsaw Puzzles Epic (49,411 at 4.67), Wood Block Puzzle: Logic Master (61,533), Blockscapes (28,491): seven of ten are block games, not jigsaws |
| jigsaw puzzles for seniors | [Vita Jigsaw for Seniors](https://apps.apple.com/us/app/id6451403685) (146,180 at 4.69), [Jigsaw Puzzles Epic](https://apps.apple.com/us/app/id796882776) (49,411), Puzzles for Seniors (3,604); one of ten under 1,000 |
| jigsaw no ads | [Jigsaw Puzzles: No Ads](https://apps.apple.com/us/app/id6762405588) (176 at 4.53), two with 0 or 1 rating, then the leaders |

- **Closest rivals.** [Whimsy Puzzles](https://apps.apple.com/us/app/id6752814851) (8 ratings) also has figure-shaped pieces; [Large Piece Jigsaw](https://apps.apple.com/us/app/id6828659516) (1 rating) has large pieces, a rim-first switch and no ads. Neither idea is ours alone.
- **Complaints read.** Only 16 reviews with 1 to 3 stars could be read (251 reviews of three apps; four other feeds were empty): 8 name advertisements or interruptions, the others missing pictures, pieces that shrink, changed rewards. A thin sample; "pieces get lost in the tray" was **not** found in it and stays our guess.
- **Our intended advantage (hypothesis, untested).** (1) Every loose piece lies in exactly one of five drawers, by rim, figure and tone; an inner drawer never holds more than eight. (2) A picture is sawn anew each time, with knobs and figures no two alike. (3) "Title only", as in the old wooden puzzles. (4) Hint can finish any piece, free. (5) No ads, no purchases.
- **Where we trail:** number of pictures (24 against thousands), largest size (54 pieces), your own photos, iPad, ratings, any player evidence. **The head terms are closed:** the leaders for "jigsaw puzzles" have 40,000 to 1,100,000 ratings.
- **Stop condition.** Fewer than 50 first downloads 60 days after going live: do not expand.
- **Standalone or suite.** No other game here is a jigsaw, uses paintings, or is played by dragging pieces. Settings, saving, languages and the sheet mechanics share code with our other games. The field is crowded, so a 4.3(a) rejection is possible.

## Design thesis
Around 1910 people sawed jigsaws from painted plywood by hand, and hid small figures among the pieces: a bird, a key, a teapot. **The game is that box, in a workshop painted milk-paint green, with a cabinet of five drawers.**

**Unconventional choice:** the picture's cut is not a level. It is sawn when you open the box, so the same painting can be another evening.

**Recognisable with name and colour hidden:** a tray with figure-shaped holes, and a birch drawer with five drawer fronts above it.

## Rules as built
- Board 300 by 400 units. 23 pieces (4 by 5 and 3 figures), 40 (5 by 7 and 5) or 54 (6 by 8 and 6).
- `scripts/cut.gd`: uneven corners, a knob on every inner edge (its place, neck, width, height and lean vary), figures sawn out over inner corners at least two apart. A piece that would be a splinter gets new edges; a bit a figure cuts off stays with the neighbour it touches. The same seed gives the same cut.
- Every piece is whole, solid and drawable; nothing overlaps and nothing is missing: `tests/test_cut.gd`, 120 cuts; a separate reviewer ran 3,808 more.
- Choose a piece and tap its place, or drag it. It is set when the tap is inside its place, or the piece within 0.42 of a cell (plus 6 units) of home. Otherwise it is back in its drawer, still chosen.
- Hint marks the place; pressed again, it sets the piece. No limit, no count.
- `scripts/sorting.gd`: rim pieces, figures, and the rest in three equal parts from light to dark by the paint's brightness. Not by colour, so nobody needs to tell red from green.
- Under the pieces: nothing, cut lines, or a faint picture. The lid can be hidden until the picture is finished.
- Finished: a star for that size; the drawers leave and the picture grows. New cut, Shelf or Next picture.

## First 30 seconds
The first launch opens "Fourteen Umbrellas" with 15 of 23 pieces set and the figure drawer open. "Tap a piece in the drawer, then tap its place." Eight pieces finish it.

## Pictures
24 paintings made for this game with image generation (`art/README.md`), one style: opaque gouache, every part full of its own things, so that every small piece has something on it. Titles and last lines are ours. 22 figures drawn by code (`tools/make_figures.gd`), six for each picture that suit it.

## Layout (nothing scrolls, 320x568 to 430x932)
Title, "?" and Menu. The tray, as large as fits. One sentence, two lines reserved. Five drawer fronts with a drawing and a count. The open drawer. Hint, Picture, Shelf.

## Visual system
- **Type.** Young Serif for titles, Commissioner 500/700 for the rest; Vollkorn for Greek and Cyrillic titles. SIL OFL. No other game here pairs these. 16 px floor, 18 px running text.
- **Tokens:** `scripts/palette.gd`; `tests/test_looks.gd` holds the limits in both looks.
- Pieces: painted face, birch edge below, dark saw line, thin light above, shadow when loose.
- Drawer fronts are square-shouldered with a heavy lower edge; the open one is brick red.

## Motion and sound
Taking a piece out, setting it, a wrong place, a drawer, a finished picture: five short sounds and pulses of the shared kit. The figures' outlines shine once at the end. Reduce motion: no shine, no confetti. State never waits for animation.

## Copy voice
The person at the saw: dry, warm, brief. "Set. You would have found it." Never "wrong", never "hurry".

## Text on the play screen
Title, one sentence of at most 14 words, three buttons. Counted by `tests/test_help_sheet.gd`.

## Help sheet
Three drawn steps, a key of every mark, three notes. A hint marks a place on the board, so there is no "Why?".

## Nudges
Rules and 40 lines in `scripts/nudges.gd`; no native bridge, so nothing is asked or sent and the switch stays hidden. What is unusual: they talk about the furniture, not the player. The lines have not been read by a person.

## Icon direction
One wooden bird-shaped piece with a whole street painted on it, in a birch tray. No text.

## Screenshot story
1 figures and a half-made street 2 five drawers 3 a chosen figure 4 a finished painting 5 the shelf 6 54 pieces 7 hint 8 larger text at dusk.

## Data
No account, ads, purchases or online play. Pictures, settings and unfinished cuts stay on the device; copy and restore as text. Builds with configuration send the shared anonymous usage statistics (switch in the Menu).

## Not doing
Timers, coins, streaks, unlocking, rotation of pieces, pieces that pile up on the board, your own photos, health claims.

## Known limits
With VoiceOver, TalkBack or a keyboard single pieces cannot be chosen or told apart; the picture can be finished with Hint alone. On small phones Larger text takes about a tenth of the board. iPhone only on Apple; on tablets the page is a phone page.

## Events for a later measurement
Only the shared kit's allowlisted events are sent (app opens, sessions, active days). Useful later, not built: picture finished (picture, size), hint used, lid hidden.
