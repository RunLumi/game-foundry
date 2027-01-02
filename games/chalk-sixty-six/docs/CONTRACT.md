# Chalk Sixty-Six: build contract (launch-factory run 20270102-063449)

This file is the agreement between the agents that build this game. The rules engine, the computer player and the screens are written by different agents from this text, not from a sibling game's code.

## Product

- Store name **Chalk Sixty-Six: Schnapsen**. Slug `chalk-sixty-six`. Bundle and package `com.streamentry.chalksixtysix`. Version 1.0.0, build 1. Godot 4.7.2, GDScript, portrait phone first, tablet supported.
- Queue rank 90, idea IR-170 (Schnapsen / Sixty-Six, "schnapsen offline"). **Demand not validated. Age fit not validated.**
- Free, no ads, no purchases, no coins, no account, no online play. Plays fully offline. Only the factory telemetry.
- One person against one computer player. No pass-and-play in 1.0.0.

## Brief (read 2027-01-02, Apple's public search and review feeds)

- **User:** an adult 40+ in Austria, southern Germany or the neighbouring countries who knows Schnapsen from the table and wants a quick hand against the computer. Age fit: unknown.
- **Job:** play a Bummerl (a game to 7) against a computer that plays properly, and trust the cards.
- **Search phrase:** "schnapsen" (Austrian storefront, German). US demand for "sixty six card game" looks small: the leader has 142 US ratings.
- **Rivals (Austrian App Store, 2027-01-02):**
  - Schnopsn - Online Schnapsen, DonkeyCat GmbH, 14,802 ratings, 4.78, updated 2026-12-30, https://apps.apple.com/at/app/id438673649
  - Schnopsn Cash - Live Schnapsen, schnopsn.com GmbH, 2,241 ratings, 4.55, updated 2026-12-16, https://apps.apple.com/at/app/id1548924371
  - Schnapsen App, Christian Sokop, 168 ratings, 3.22, updated 2026-05-18, https://apps.apple.com/at/app/id716537046
  - Bauernschnopsn Viererschnapsen, DonkeyCat GmbH, 384 ratings, 4.9 (the four-player game), https://apps.apple.com/at/app/id6801564997
  - Schnapsen 66 Online, Cherrytap e.U., 4 ratings, https://apps.apple.com/at/app/id6670622859
- **Recurring complaint:** distrust of the deal. Of the 150 newest Austrian reviews of the leader, 119 have three stars or fewer, and most of those read say the cards are not dealt at random ("Kartenverteilung", "the computer announces 40 four hands in a row", "rigged"). The same in 76 of 111 for Schnopsn Cash. Older reviews of Schnapsen App say marriages were not counted, the trump exchange and closing did not work, and ads were aggressive. Sample: only the newest reviews, Austrian storefront, one reading. Whether the rivals' deals are in fact unfair is unknown and we never say so.
- **Our measurable advantage (corrected 2027-01-02 after the independent review; a hypothesis until checked against the rivals in play):**
  The first version of this list said "No rival's listing read today shows this". That was wrong. The review read 31 listings on 2027-01-02 and found related things in several of them: schnapsen.at shows a fingerprint of the shuffle before the first card and publishes its algorithm; another rival shows a shuffle number after each game; one has a luck meter; several say that the computer sees only its own cards. Three of our own games (Gin Rummy Table, Prop and Cop, Rooftop Two) already have an "Is the deal fair?" tally. The fixer did not re-read those listings: the list below is what the review left standing.
  1. **The whole pack, laid out.** After every hand the player can open the pack and see all 20 cards in the order they lay, each with where it went (your five, their five, the card turned up, the talon with who drew which). Not found in the 31 listings read on 2027-01-02. Not a claim that nobody does it.
  2. **A tally per side of dealt trump aces and marriages.** A running count since install of what each side was dealt in its first five cards: trump aces, marriages, royal marriages and card points, for the player and the computer side by side. Not found in the 31 listings either. A tally of the deal as such is not new: three sibling games have one.
  3. **Where we were behind, and what this build does about it.** schnapsen.at's fingerprint with a published algorithm was stronger on verifiability than anything this game had at review: a fingerprint shown before the first card commits the game to a pack before play. This build now shows its own (the first 8 hex characters of SHA-256 over the shuffle number and the 20 card numbers, on the table before the first card, on the slate during the hand, and on the opened pack beside the shuffle number), and the shuffle and the format are written out in README.md and on the "?" sheet so that anybody can recompute both. That closes a gap; it is not a lead. Nobody has compared the two in play.
  4. **A computer that sees only its own seat**, checked by a test, and that plays the end exactly once the talon is gone. Several rivals say the same of theirs; ours is a tested property of the code, which a listing cannot show.
  5. No coins, no ads, no account, every rule switch free.
  Never written anywhere: "provably fair", "certified", "guaranteed".
- **Where we will lose:** no online play, no tournaments, no German-suited (doppeldeutsche) cards in 1.0.0, no four-player Bauernschnapsen.
- **Stop condition:** if after 60 days on the store it has under 30 installs, or Apple or Google call it repetitive, it gets no further work and the deal record moves into an existing card game as a feature.

## Rules (Austrian Schnapsen for two)

The rules agent must check each point below against pagat.com ("Schnapsen") and the German Wikipedia article before coding, record the two sources with the date in `DESIGN.md`, and follow the sources where this text is wrong.

- 20 cards: ace 11, ten 10, king 4, queen 3, jack 2 in four suits; 120 card points in all.
- Deal: three cards each starting with the non-dealer, the next card face up as trump, two more each. The other nine lie face down across the trump card. The non-dealer leads. The deal alternates.
- Talon open: any card may be played. The led suit's higher card wins unless a trump is played. The winner draws first, then the loser; the loser of the last trick before the talon runs out gets the face-up trump card. The winner leads.
- Marriage: the player on lead shows king and queen of one suit and leads one of them: 20, or 40 in trumps. The points count only once that player has won a trick.
- Trump jack: the player on lead may swap the trump jack for the face-up trump card before leading, while the talon is open (check the exact minimum talon size in the sources).
- Closing: the player on lead may turn the trump card face down before leading (check the minimum talon size). Nobody draws any more. From then on, and also after the talon has run out: follow suit and beat the card if you can; otherwise follow suit; otherwise trump; otherwise any card.
- Going out: a player with 66 or more (tricks plus counted marriages) may say so when on lead or right after winning a trick or showing a marriage. The hand ends at once.
- Game points: 3 if the loser has no trick, 2 if the loser has under 33, otherwise 1. A wrong claim, or a closer who fails to reach 66, gives the opponent 2, or 3 if the opponent had no trick at the moment of closing (check). If the talon ran out and nobody claimed, the winner of the last trick wins the hand. (2027-01-02, after review: with "Count my points" off this is taken literally. A 66 nobody called counts for nothing: the last trick wins 1 whatever the card points, and a closer who has not called has failed. See RULES-NOTES.md.)
- Bummerl: first to 7 game points, counted down from 7 on the slate. The loser gets a Bummerl (a chalk dot); a loser still on 7 gets a Schneider (counts as two dots).
- Switches (all free, on the slate's rule card): "Count my points for me" (on by default; off means the player must call 66 themselves and a wrong call costs the hand), four-colour suits, and any regional variant the sources show to be common. Keep the list short.

## The sealed pack (the product's main promise: every sentence here must be true of the code and is tested)

- `Deal.shuffle(seed)` is a pure function from a 64-bit seed to an order of 20 cards. The seed comes from the operating system's random source when a hand starts. Nothing else feeds it: not the score, the level, the history, or who is ahead. A test reads the source of the dealing path and fails if it references score, level or history, and a statistical test over at least 200,000 deals shows both seats get trump aces and marriages equally often within a stated tolerance.
- The order and the seed are saved before the first card is shown. The computer player is given only a view object of its own seat: its hand, the face-up card, cards played, what the opponent has shown (marriage partner, exchanged jack) and counts. It never receives the pack. A test fails if the AI entry point can reach the pack or the opponent's hand.
- After the hand, "Open the pack" lists positions 1 to 20 with the card and its destination (your first three, their first three, trump, your two, their two, then the talon in draw order with who drew each).
- `Deal.fingerprint(seed, pack)` is a pure function: the first 8 hex characters of SHA-256 over the ASCII text `<seed in decimal>:<c1>,<c2>,...,<c20>`. It is shown before the first card of a hand, saved with the hand before that, checked against the pack at every load, and shown again on the opened pack (added 2027-01-02).
- A saved hand is accepted at a load only if it follows from its pack: the hand is dealt again from the seed and the saved tricks, marriages, swap and close are played through the rules; the result must equal the saved state. The sentence "Shuffled once ... The order was not touched again." is written only over a pack that passed (added 2027-01-02).
- The tally counts, per seat, since install: hands, trump aces in the first five, marriages in the first five, royal marriages in the first five, and the mean card points of the first five. It shows plain counts. It never says "fair" or "proved": it shows the numbers.

## Engine API (owned by the rules agent; pure, no scene, no autoload)

Files in `games/chalk-sixty-six/scripts/`: `deal.gd`, `rules.gd`, `seat_view.gd`, `ai.gd`, `endgame.gd`, `hint.gd`, `tally.gd`. Tests in `tests/test_rules.gd`, `tests/test_deal.gd`, `tests/test_ai.gd`, `tests/test_hint.gd`.

The rules agent writes the exact signatures at the top of `rules.gd` within its first twenty minutes as a doc comment block named `## API`, then keeps them stable. Required shape:

- Cards are ints 0..19 (`suit * 5 + rank`, ranks J Q K 10 A low to high); helpers `Rules.suit(c)`, `Rules.rank(c)`, `Rules.points(c)`.
- `Rules.new_hand(seed: int, dealer: int, options: Dictionary) -> Dictionary` returns a hand state that is a plain Dictionary of ints, arrays and strings, safe for `var_to_str` and JSON, so saving is trivial.
- `Rules.legal_actions(state) -> Array` of action Dictionaries: `{type: "play", card}`, `{type: "marriage", suit, card}`, `{type: "exchange"}`, `{type: "close"}`, `{type: "claim"}`.
- `Rules.apply(state, action) -> Dictionary` returns a new state plus an `events` array (card played, trick won by, drew card, marriage shown, talon closed, hand over with reason and game points) that the screens animate. Illegal actions are refused with an error code and leave the state unchanged.
- `Rules.hand_result(state)`, `Rules.bummerl_apply(match, result)`.
- `SeatView.of(state, seat) -> Dictionary`: only what that seat may know.
- `AI.choose(view, level, rng_seed) -> action` with three levels. The levels must differ measurably: a test plays at least 2,000 Bummerls per pairing and the stronger level wins more than half with a stated margin. Once the talon is gone the strongest level plays the exact best line (full search from the view, where the opponent's hand is known from the cards seen).
- `Hint.for_view(view) -> {action, reason_key, reason_args}`. Every reason must be a true statement about the position; a test checks each reason kind against the state over many random positions. When it cannot prove anything it says the plain fact it used ("your highest trump", "keeps the marriage"), never "best move".

Tests first. The rules tests play at least 200,000 random hands to the end checking invariants (120 points conserved, 20 cards accounted for, every state has a legal action or is over, save and load round-trips mid-hand, no action legal that the written rules forbid, an independent referee written separately in the test agrees on every trick winner and score).

## Identity (owned by the screens agent; details in DESIGN.md)

- **A slate and chalk.** In a tavern the score of a Bummerl is chalked on a slate. The slate is the home of the app: the score, the rule switches, the tally and the opened pack are all chalk on slate. The play screen is the wooden table seen from above, with the slate's corner in view carrying the two countdown numbers.
- Signature moment: **closing the talon**. The player turns the trump card over with a drag (a tap on the same card with a confirm also works). The slate shows a chalk line under the closer's name.
- Second signature: after the hand the pack fans out in one row of twenty, in order, and each card slides to the place it went.
- Printed-looking cards with large corner indices and a four-colour option; court cards are illustrated. Use the repo's kit card faces (`scripts/kit/card_face.gd` from the Parlor kit) unless they cannot show courts; do not copy another game's `cards.gd` or `courts.gd`.
- Palette: slate grey-green, chalk white, one red chalk, brass, beech wood. Type: a chalk hand for numbers and titles plus a highly legible sans for text, both OFL from github.com/google/fonts, and a pairing no sibling uses with this palette.
- Do not copy `pages.gd`, `save.gd`, `main.gd`, menu, help or layout helpers from any sibling game. Only the vendored kits (addons, `scripts/kit`, `scripts/foundry`, `scripts/telemetry`, sfx) and the language loader may be copied. Earlier games were judged "one template" for exactly this (4.3(a)).
- No Vietnamese anywhere. 36 languages: English plus 35.
