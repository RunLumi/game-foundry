# Chalk Sixty-Six: rules notes (rules and computer-player agent)

Written 2027-01-02; changed the same day after the independent review (see "Changed after review" below). The engine API is the `## API` block at the top of `scripts/rules.gd`; the view keys are at the top of `scripts/seat_view.gd`, the tally keys at the top of `scripts/tally.gd`.

## Sources

Both read on 2027-01-02 through a web fetch tool that returns an AI summary of the page with short quotes. I did not see the raw pages. Where a point below rests on a quoted sentence I say "quoted"; where it rests on the summary's wording I say "summary".

- pagat.com, "Schnapsen": https://www.pagat.com/marriage/schnaps.html
- German Wikipedia, "Schnapsen": https://de.wikipedia.org/wiki/Schnapsen

The engine plays the ordinary ("soft", Viennese) game that both pages describe first. The "sharp" game (tricks face down, no looking back, jack and marriage need a trick first) is not offered.

## What the contract said, what the sources say, what the engine does

| Point | Contract text | pagat | de.wikipedia | Engine |
| --- | --- | --- | --- | --- |
| Cards, points, deal 3-trump-2, non-dealer leads, deal alternates | as stated | same (summary) | same (summary) | as stated |
| Talon size | "the other nine lie face down across the trump card" | ten cards with the trump card (quoted: "These ten cards form the talon") | nine on the face-up card (summary) | 9 face down + trump card; `talon_count` counts 10 |
| Drawing | winner first; loser of the last trick before the talon ends gets the trump card | same (quoted: "the last face-down card goes to the winner of this trick and the face-up trump to the loser") | winner first (quoted); does not say who gets the trump card | as pagat |
| **Jack exchange, minimum talon** | "check" | soft game: while cards remain in the talon and it is not closed (quoted: "as long as cards still remain in the talon"); only the sharp game forbids it with two cards left | quoted: "Liegt nur noch eine Karte als Talon auf der offenen Trumpfkarte, darf man austauschen, jedoch nicht zudrehen." | allowed on lead while the talon is open and not used up, **down to the last two cards** (trump card + one) |
| Jack exchange before the first lead | not said | not addressed for the soft game (summary) | allowed (quoted: "Die Vorhand darf die Trumpfkarte auch vor dem Ausspielen der ersten Karte austauschen.") | allowed |
| **Closing, minimum talon** | "check" | soft game: no minimum stated; sharp game: not with two cards left | not with one face-down card on the trump card (quote above) | needs **two or more face-down cards** on the trump card (`talon_count >= 4`). Wikipedia followed; pagat's soft text would also allow it with one |
| Closing before the first lead | not said | quoted: "The talon can only be closed after drawing a replacement card, when the players have hands of five cards each." The fetch summary read this as "not before the first lead" | silent | **allowed**. Both hands hold five cards at the first lead, so I read pagat's sentence as "not between a trick and the draw". **Ambiguous, not verified against a source.** One line to change: `can_close` in `rules.gd` |
| Exchange and then close in one turn | implied | allowed (summary) | not addressed | allowed |
| After closing or with the talon used up | follow suit and beat; else follow; else trump; else any | same (summary) | same (summary) | as stated |
| Marriage: which card is led | "leads one of them" | soft: either; sharp: the king | either (summary) | either |
| **Marriage points without a trick** | "count only once that player has won a trick" | quoted: "the score does not count until the melder has taken a trick"; a later trick makes them count; none by the end = zero | summary: if the announced card is beaten and the player wins a trick later, the points count; with no trick at all they do not (quoted: "zählen die durch die Ansage erzielten Augen nicht") | shown points wait in `marriage_points`; they count from the seat's first trick, **earlier or later** (event `marriage_counted`). A seat without a trick has 0 points and loses 3 |
| Marriage without a trick and going out at once | not said | not stated; follows from the rule above (summary) | not stated | not possible: the points do not count yet; such a claim is a wrong claim |
| **When one may go out** | "when on lead or right after winning a trick or showing a marriage" | quoted: "A claim may be made just after winning a trick or just after declaring a marriage, but not at any other time." | after winning a trick or an announcement (summary) | the leader may claim before leading **from the second trick on** (it has then just won a trick), or together with a marriage (`"claim": true`). Not before the first lead of the hand, never as follower |
| Game points 1/2/3 | 3 no trick, 2 under 33, else 1 | same; 33 gives 1 (summary) | same (32 or fewer gives 2) | as stated |
| Closer wins | not said | quoted: "the score is based on the tricks and points that the opponent had at the moment when the talon was closed" | same (quoted: "im Zeitpunkt des Zudrehens"); tournaments count at the end | at the moment of closing; switch `tournament_close` counts at the end |
| **Closer fails** (runs out under 66, or the opponent goes out first) | "2, or 3 if the opponent had no trick at the moment of closing (check)" | same (summary of explicit text) | same (summary) | as stated. Reasons `close_failed` and `close_beaten` |
| **Wrong claim** | "gives the opponent 2, or 3 if ..." | opponent scores 2, or 3 if it has no trick yet; pagat warns that 1 can be abused | **differs**: "gewinnt der Gegner so viele Punkte, wie der Spieler gewonnen hätte" | pagat and the contract: **2, or 3 if the opponent has no trick** at that moment (for a closer's wrong claim: no trick when it closed) |
| **Last trick** | "if the talon ran out and nobody claimed, the winner of the last trick wins the hand" | quoted: "the player who takes the last trick wins the hand, scoring one game point" | last trick wins; not after a close (summary) | talon used up, nobody at 66: last trick wins **1**. After a close there is no last-trick win: the closer under 66 has failed |
| Last trick taken with 66 that nobody said (only with counting off) | not said | the two quoted sentences above, taken together: a claim is made "just after winning a trick or just after declaring a marriage", and when the talon is used up and nobody has claimed, "the player who takes the last trick wins the hand, scoring one game point" | not addressed | **changed 2027-01-02 (review finding 6), sources followed literally:** a 66 that was never called counts for nothing. Talon used up: the last trick wins **1** whatever the card points of either seat. After a close: the closer who has not gone out has **failed** (2 to the opponent, or 3 if it had no trick at the close), also when the closer holds 66 or more, and also when the opponent holds an unsaid 66. Before the change the winner of the last trick who had 66 was scored as having gone out (1/2/3): that was the first rules agent's own choice and is removed from `rules.gd`, from the test's referee and from the exact search |
| Bummerl | to 7, counted down; Schneider (loser still on 7) = two dots | down from 7 (quoted); does not explain Bummerl or the two dots | down from 7; 7:0 counts two Bummerl, one in tournaments (summary) | `bummerl_apply`: `dots` 1, or 2 when `schneider` |
| Failing to follow suit (Renonce) | not said | not in the summary | loses the hand, 3 to the opponent | cannot happen: the engine refuses the card (`must_follow`) |

## Changed after review (2027-01-02)

- **The rule.** `rules.gd`, `_reply`: 66 ends the hand by itself only for a seat whose `auto_claim` is true. A seat that counts for itself goes out by `claim` on lead (or a marriage with `"claim": true`); after the last trick nobody is on lead, so nothing can be called. The engine does not offer a call after the last trick: a counting-off seat that reaches 66 only with the very last trick scores it as the last trick (1), or, as a closer, has failed. That is stricter than a table where a player may say "66" as the last trick is gathered; it is the reading the review asked for, and the slate says it under the switch.
- **The reviewer's positions**, replayed from their seeds in `tests/test_rules.gd` (`unit_claims`): seed 715678941370277840, dealer 1: `last_trick`, 1 game point (was `claim`, 2). Seed -4121985639236580306, dealer 1: `close_failed`, 3 to the opponent (was `claim`, 3 to the closer). Five built positions beside them (unsaid 100 card points; the other seat's unsaid 93; a closer's unsaid 70; the defender's unsaid 67; counting on).
- **The referee** in `tests/test_rules.gd` (`Ref.step`) lost the same leniency; engine and referee agree on 200,000 random hands (numbers below).
- **The exact search** (`endgame.gd`) takes `m`: bit 0 the leader, bit 1 the follower must call 66 itself. For such a side a 66 reached with the last trick does not end the hand as a claim. Without this the hint's "wins the hand with at least N game points" would have been false in those positions; `tests/test_hint.gd` checks every such sentence by a full search through `rules.gd`.
- **The computer player in the game** now has its points counted by the engine (`bout.gd`, `options()`: `auto_claim = [the switch, true]`): it goes out the moment it has 66, which the table shows as "Resi calls 66.", so it can never leave a 66 unsaid. In `tests/test_ai.gd` the levels still play half their Bummerls with both seats counting for themselves; there "left unsaid" now means: had 66 on lead, with the call legal, and did not call, or showed a marriage to 66 with a trick in hand and without the call. 0 in every pairing. Hands in which 66 was reached only with the last trick are counted separately and printed (they cannot be called).
- **Wording on the slate.** "Nobody called 66. You took the last trick." and "You closed the talon and did not go out." are true with counting on and off.

Switches in the engine (`options`): `auto_claim` per seat ("Count my points for me") and `tournament_close`. No other variant is built. "Sharp" rules and German-suited names are left out on purpose.

## The sealed pack: what the code does

- `Deal.shuffle(seed)` is SplitMix64 driving a Fisher-Yates shuffle with unbiased index draws. Its output for seven seeds is pinned in `tests/test_deal.gd` against a separate Python implementation (`tools/check_pack.py`, which anybody can run).
- `Deal.fingerprint(seed, pack)` (added 2027-01-02): the first 8 hex characters of SHA-256 over `"<seed>:<c1>,...,<c20>"`. Pure; pinned for the same seven seeds against Python's `hashlib`. The exact recipe is in README.md.
- `Rules.new_hand(seed, dealer, options)` calls `Deal.shuffle(seed)` and `Deal.layout(pack, dealer)` and nothing else touches the cards. Options never reach the deal (tested).
- `state["pack"]` is never written after `new_hand`; talon cards leave in pack order (tested on 3,000 hands and, through the referee, on 200,000).
- `Deal.os_seed()` is the one impure function: 8 bytes from Godot's `Crypto.generate_random_bytes`. The screens must call it when a hand starts, pass nothing else into `new_hand`'s seed, and save the state before showing a card. That call and the save are the screens' part; since 2027-01-02 `tests/test_table_talk.gd` checks that the hand and its fingerprint are in the save file while the pack still lies face down.
- `Deal.report(state)` is "Open the pack".
- The seed is kept in the state as a decimal string, because JSON numbers lose 64-bit precision. After reading a state or match from JSON call `Rules.normalize`.

## For the screens

- `Rules.apply` returns `{ok, error, state, events}`, not a bare state.
- `draw` events carry the card for both seats. Show the other seat's draw as a card back. Never pass events or the state to the computer player; pass `SeatView.of(state, its_seat)`.
- The computer decides one action per call: it may answer `exchange`, then (called again) `close`, then a card.
- Advice for options: `{"auto_claim": [<the switch>, false]}` with the person on seat 0 gives a visible `claim` event from the computer. With the person's switch off, the person's marriage may carry `"claim": true`, and `claim` is offered on lead.
- My four tests use neither the scene tree nor the save folder; they may be listed in `tests/independent.txt`.
- Test sizes can be scaled with `C66_HANDS`, `C66_DEALS`, `C66_BUMMERLS`, `C66_HINT_HANDS`, `C66_TIMING`, `C66_THREADS`. Defaults are the contract's minimums (200,000 hands, 200,000 deals, 2,000 Bummerls per pairing). The tests start up to 8 threads.

## Hint reasons

`Hint.for_view(view)` returns `{action, reason_key, reason_args}`. The action is what level 3 would do. Each reason is checked against the full position in `tests/test_hint.gd`. `{card}` is a card number (name it as "ace of hearts"), `{suit}` a suit number; the rest are plain numbers. Suggested key in the language files: `hint_<reason_key>`.

| reason_key | English master sentence | placeholders |
| --- | --- | --- |
| `none` | (no hint: not this seat's move) | |
| `claim_66` | You have {points} points. That is enough: go out. | points |
| `exchange` | Swap your trump jack for the {card} that lies face up. | card (the face-up card), jack |
| `close` | You have {points} points and need {need} more. Closing stops the drawing; from then on they must follow suit. | points, need |
| `marriage_out` | King and queen of {suit}: {value} points bring you to {total}. That is enough to go out. | suit, value, total |
| `marriage_waits` | Show king and queen of {suit} for {value} points. They count as soon as you win a trick. | suit, value |
| `marriage` | Show king and queen of {suit}: {value} points bring you to {total}. | suit, value, total |
| `only_card` | This is the only card you may play. | card |
| `exact_win` | Every card is known now. Played right from here, this card wins the hand with at least {game_points} game points, whatever they play. | card, game_points (1 to 3; needs a singular form) |
| `exact_least_loss` | Every card is known now. The hand cannot be won; no card loses less than this one ({game_points} game points). | card, game_points |
| `takes_and_out` | This takes the trick and brings you to {total}: enough to go out. | card, total |
| `sure_trick` | They cannot hold a card that beats your {card}. | card |
| `cheapest_winner` | Your lowest card that takes this trick. The trick is worth {points}. | card, points |
| `takes_trick` | This takes the trick, worth {points}. | card, points |
| `cannot_win_lowest` | You cannot take this trick. This card gives away the fewest points. | card |
| `keeps_marriage` | This keeps your king and queen of {suit} together. | card, suit |
| `highest_trump` | Your highest trump. | card |
| `lowest_card` | None of the cards you may play is worth less. | card |
| `only_of_suit` | Your only {suit}. | card, suit |
| `highest_of_suit` | Your highest {suit}. | card, suit |
| `keeps_higher` | You keep a higher {suit} back. | card, suit |

What each one means exactly (this is what the test checks):

- `exact_win`, `exact_least_loss`: only with the talon used up. A search through `rules.gd` from the position after the card confirms the value.
- `takes_and_out`: with counting off the hand does not end by itself; the seat is then on lead and a claim is right.
- `sure_trick`: on lead; no card in the other hand beats it.
- `cheapest_winner`: no card that is allowed and takes the trick has fewer card points.
- `cannot_win_lowest`: no allowed card takes the trick and none has fewer card points.
- `keeps_marriage`: following; the seat holds king and queen of {suit} and the card is neither.
- `highest_trump`: on lead; a trump, and no higher trump in hand.
- `lowest_card`: no allowed card has fewer card points.
- `highest_of_suit`: two or more of the suit in hand and none higher. `keeps_higher`: a higher one of that suit is in hand.

## The computer player

- Level 1: the simple rules on half of its moves, a random legal card on the others. Never closes.
- Level 2: simple rules. Never closes.
- Level 3: level 2 while the talon is open, and in addition: closes when the lead it would make wins against at least 85 % of 20 sampled opponent hands; plays the last open trick by trying each card that can be the face-down one; exact search once the talon is used up; after a close, exact search over up to 24 sampled opponent hands that fit what the opponent has shown and failed to follow.
- Not done: level 3 does not search while three or more face-down cards remain; there it plays level 2's rules. It does not model what the opponent's plays suggest about its hand in the open phase.

## API changes

- 2027-01-02, minutes after the first API block: `Deal.report` entries for place 7 also carry `"exchanged"` and `"jack_taken_by"`. Nothing else has changed since the block was written.

## Measured again after the rule change (same PC, full suite run of 2027-01-02, default sizes, 8 threads)

| File | Checks | Failures | Seconds |
| --- | --- | --- | --- |
| `test_rules.gd` (200,000 random hands, 3,256,602 actions, against the referee) | 31,600,061 | 0 | 75.2 |
| `test_deal.gd` (200,000 deals, seven fingerprints, 5,000 more) | 34,260 | 0 | 8.0 |
| `test_ai.gd` | 27,735 | 0 | 52.8 |
| `test_hint.gd` (89,487 hints over 6,000 hands) | 89,549 | 0 | 32.8 |

Strength, 2,000 Bummerls per pairing (half of them with both seats counting for themselves, under the new rule): level 2 against level 1 1,730 (86.5 %); level 3 against level 2 1,596 (79.8 %; before the change 1,570, 78.5 %); level 3 against level 1 1,891 (94.5 %; before 1,881, 94.0 %). Level 3 closed 2,950 times against level 2 and won 2,588 of those hands (88 %). No illegal action, no wrong claim, no 66 left unsaid on lead. Hands in which 66 was reached only with the last trick by a seat counting for itself (scored as the last trick): 689, 784 and 527 of 13,254, 12,944 and 10,871. Longest hint in this run 57.1 ms (19.9 ms in the first measurement; other programs were running beside the suite, so this is not a clean timing). The tables below are the first measurement, before the change.

## Measured on the build PC (Windows 11, Godot 4.7.2 headless, 2027-01-02)

Each file was run as `Godot --headless --path games/chalk-sixty-six --script res://tests/<file>`, default sizes. All four passed; no script errors.

| File | Checks | Failures | Seconds, 8 threads | Seconds, 3 threads |
| --- | --- | --- | --- | --- |
| `test_rules.gd` (248 built-position checks, then 200,000 random hands, 3,256,602 actions, against the second referee) | 31,600,011 | 0 | 75.5 | 99.2 |
| `test_deal.gd` (200,000 deals, 3,000 hands for the pack report) | 29,247 | 0 | 8.2 | not run |
| `test_ai.gd` (5,399 view comparisons, 270 exact-end positions, 3 x 2,000 Bummerls) | 27,345 | 0 | 71.3 | 64.0 |
| `test_hint.gd` (89,434 hints over 6,000 hands) | 89,496 | 0 | 33.1 | not run |

Strength, 2,000 Bummerls per pairing, seats and first deal alternating (8-thread run; the 3-thread run uses other seeds and gave 86.4 %, 79.0 %, 94.0 %):

| Pairing | Bummerls won by the stronger | Share | Floor in the test |
| --- | --- | --- | --- |
| level 2 against level 1 | 1,730 of 2,000 | 86.5 % | 75 % |
| level 3 against level 2 | 1,570 of 2,000 | 78.5 % | 65 % |
| level 3 against level 1 | 1,881 of 2,000 | 94.0 % | 85 % |

Level 3 closed 3,259 times against level 2 and won 2,879 of those hands (88 %). No illegal action, no wrong claim and no unsaid 66 in about 545,000 moves.

Milliseconds per decision, one thread, this PC (not measured on a phone):

| Level | Part of the hand | Mean | Longest |
| --- | --- | --- | --- |
| 1 | any | 0.014 | 0.03 |
| 2 | any | 0.015 | 0.06 |
| 3 | talon open, three or more face down | 0.22 | 6.9 |
| 3 | last open trick | 2.2 | 15.1 |
| 3 | after a close | 1.4 | 19.8 |
| 3 | talon used up (exact) | 0.05 | 0.35 |
| hint | any | not recorded | 19.9 |

Deal symmetry over 200,000 deals (seeds `i * 2654435761 + 97`), first five cards, non-dealer against dealer: ace of trumps 42,291 : 42,350; marriages 41,990 : 42,078; royal marriages 7,017 : 6,922; mean card points 29.996 : 30.009. Bound used: counts may differ by 5 x sqrt(sum of the two counts) (1,455, 1,450 and 590 here); means by 0.130. Every card in every place: expected 10,000, worst distance 314, allowed 487.

Mutation check (done once by hand, then reverted): five wrong rules put into `rules.gd` one at a time (33 gives 2; loser draws first; closing with one face-down card; marriage counts without a trick; no duty to trump) were each caught by both the built positions and the random hands.
