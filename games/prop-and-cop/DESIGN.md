# Prop & Cop — design brief

Store name **Solo Whist: Prop & Cop**; on the phone **Prop & Cop**; bundle and package `com.streamentry.propandcop`; version 1.0.0, build 1. Idea IR-153 (Solo Whist), rank 57 of the queue. **Demand not validated. Age fit not validated.**

Skills: none of the packaged game skills was loaded for this build; the repo's briefs and the shared gates were used.

## Brief
- **Player and job.** A person of 40 or older, first of all in Britain, who knows solo whist from a grandparent, a pub or a train, has nobody to make up a four, and wants to play a few hands offline.
- **Search phrase.** "solo whist" (GB, en-GB); second "solo whist offline". Search volume: unknown.
- **Desk screen, Apple GB and US, 2027-01-01** (Apple's search API and public review feed; nothing installed or played). For "solo whist" the first ten British results are plain whist, bid whist, knockout and Romanian whist; none has "solo whist" in its name, and the descriptions of the six read do not mention the game. All ten have under 1,000 ratings in Britain.

| Rival | British ratings, average | Reviews read, 1 to 3 stars |
|---|---|---|
| [Classic Whist](https://apps.apple.com/gb/app/classic-whist-card-game/id1500191316) 4.2.5 | 212 at 4.59 | 49, 11 |
| [Whist - Expert AI](https://apps.apple.com/gb/app/whist-expert-ai/id1541769045) 5.20 | 122 at 4.61 | 10, 6 |
| [Knockout Whist Gold](https://apps.apple.com/gb/app/knockout-whist-gold/id733772217) 2.9.7 | 99 at 4.55 | 5, 0 |
| [Whist - Card Game](https://apps.apple.com/gb/app/whist-card-game/id974979782) 2.2 | 94 at 4.05 | 19, 16 |
| [Whist Cards](https://apps.apple.com/gb/app/whist-cards/id1581872524) 12.5.6, online | 60 at 4.00 | 29, 22 |

Reviews from the GB, US, AU and CA feeds, up to two pages each. All free to download; what they sell was not checked. Grossing rank and downloads: unknown. These are neighbours, not copies: nobody was found who offers the game itself, which can also mean that nobody looks for it.

- **What comes back in the low reviews** (read by the agent): "never more than three trumps", deals that feel rigged; cards and numbers too small to read; partners and opponents who throw aces away; advertisements; no way to see who led or who holds what.
- **Our intended advantage (hypothesis, untested).** (1) The game itself, with all its bids. (2) The other players get only what a person in their seat can see; a test deals the hidden cards differently and the choice stays the same. (3) The score sheet counts trumps, aces and kings dealt to you and to the others. (4) Cards 74 points wide on a 375-point phone, in two rows. (5) Each card lies under the name of its player.
- **Where we trail:** ratings, any player evidence; iPad; play against people; hand replays and statistics as deep as Classic Whist's; the computer players are decent, not masters.
- **Stop condition.** Fewer than 50 first downloads 60 days after going live: do not expand.
- **Standalone or suite.** Hearts Table, Spades Table, Euchre Table and Pinochle Parlor are trick games too. None has an auction of contracts for one against three, a partner found by bidding, or a contract to win nothing. The phrase has its own audience, in another country. Menu, saving, languages and sheets share code with our other games, so a 4.3(a) rejection is possible.
- **Passed over in the queue on 2027-01-01:** ranks 48 to 56 (reasons in `games/wake-the-cat/DESIGN.md`). 58 (bowling) cannot be judged without a phone; 59 (Sokoban) stays open and comes next: for "sokoban" nine of ten US results have under 400 ratings.

## Design thesis
**Four people, a rug over their knees, and a train.** Solo was a commuters' game. Every rival shows green felt; this is a compartment with a window.

**Signature interaction:** a bid is a pasteboard railway ticket: how many tricks, for how many travellers, face up or not. One can choose without knowing what "abundance" means.

**Unconventional choice:** the four cards of a trick do not lie in a cross but side by side, each under its player's name, in the order of play. It costs the look of a card table and answers "whose card was that?" for good.

**Recognisable with name and color hidden:** a landscape strip with telegraph poles, a tartan, four name plates in a row, a luggage label.

## Rules as built
After [pagat.com](https://www.pagat.com/boston/solowhist.html), read 2027-01-01.
- Cards are dealt in threes and the last four singly; the last card is the dealer's and shows the trumps.
- Bidding from the dealer's left, as often round as needed: prop, cop, solo (5), misère, abundance (9, own trumps), abundance in the turned-up suit (only over an abundance), open misère, all thirteen (no trumps, the bidder leads). Who has passed is out, except that the first to speak may still accept a lone proposal. A proposal nobody takes may be raised or thrown in.
- The dealer's left leads, except in all thirteen. An open misère is laid down after the first trick.
- Each of the others pays or gets: solo 1, misère 2, abundance 3, open misère 4, all thirteen 6. With a partner each wins or loses 1. No overtricks. Points, never money.
- All pass: thrown in, the next one deals, the hand does not count.
- A hand stops as soon as it is decided; a switch plays it to the end.
- A journey is 4, 8 or 12 hands.

## The other players
`scripts/brain.gd`. `look()` copies what one seat may know; nothing else is read after that. The unseen cards are dealt at random in ways that fit (suits somebody has run out of, the turned card, an open hand; of three deals the one that suits the bidder best), each possible move is played out with simple manners, and the most successful one is taken. Easy 5, steady 16, sharp 40 deals for each move; the hint 60. Winnie wants to be surest before she bids, Ted least.
Cards that nobody at a table would play are left out first (a higher card than needed, taking a trick from the own side as last player), and when the imagined deals cannot tell two cards apart, plain whist manners decide. `tests/test_manners.gd` holds both over 150 hands.
Measured with `tools/measure.gd` on 2027-01-01 (1,050 hands, steady): 16 % thrown in; prop and cop made 166 of 271 (61 %), solo 393 of 560 (70 %), misère 12 of 23, abundance 10 of 19, open misère 3 of 6. Against people: unknown.

## The hint
Names the move that worked most often, lights the card or the ticket, and says why. A reason is given only when it can be checked from what the player has seen ("Nobody can beat this card"); otherwise the sentence says how many deals were tried. For a bid it says in how many imagined deals it was made; imagined deals are kinder than real ones (a review measured 86 against 69 in 100 for solos), and the help sheet says so. `tests/test_words.gd` checks every reason against the real cards.

## First 30 seconds
Straight into a hand that can be made: five hearts with ace and king. "Count your sure tricks. Five on your own make a solo." Tap Solo, tap a card. Seed 797: following the hint it is made in nine tricks (`tests/test_flow.gd`).

## Layout (375x600 to 430x932; smaller phones show the 375 layout scaled)
Title, score, "?" and Menu. The window: number of the hand, landscape, luggage label with the trumps. The rug: four plates, and under them the trick or the tickets. One sentence, two lines reserved. The hand in two rows. Hint, take back, last trick, main button. Nothing scrolls. A card's strip is 46 points wide on a 375-point phone.

## Visual system
- **Railway poster:** flat colour, dark navy edge, no gradients. Crimson and cream by day; at night the lamp is on and the hills are blue.
- **Cards.** Drawn by code at the size they are shown: index and pip in two corners, the full pattern of pips, large aces, and twelve double-ended court figures of our own (`art/`): guards and porters, queens in travelling hats, kings with watch and lantern. Two colours or four. No other deck was used or traced, so the open question about the LGPL decks (`docs/decisions/2026-12-20-real-card-deck-library.md`) does not arise. Other card games may take `scripts/cards.gd`.
- **Type.** Limelight for the name and Latin headings, Commissioner for everything else. SIL OFL. No other game here pairs these. 16 px floor, 18 px running text.
- **Tokens:** `scripts/palette.gd`; `tests/test_looks.gd` holds the limits in both looks.
- Nothing by color alone: suits differ in shape, the winner has a ring, the player of the contract a star, the dealer a small card.

## Motion and sound
A card slides from its player's side in a quarter of a second; the train moves on after each trick and stands at a stop when the hand is over. Short sounds and pulses of the shared kit. Reduce motion: everything is simply there. State never waits for animation.

## Copy voice
A well-mannered fellow passenger. Never "wrong", never "hurry".

## Text on the play screen
One sentence of at most 14 words; at most 30 words in all. Counted by `tests/test_help_sheet.gd`.

## Nudges
Rules and 40 lines in `scripts/nudges.gd`; no native bridge, so nothing is asked or sent and the switch stays hidden. What is unusual: they report from the compartment where the hand was left. The lines have not been read by a person.

## Screenshot story
1 a court-rich trick and "your card" 2 the tickets 3 a hint with its reason 4 solo made, the stop 5 the open misère 6 the fair deal sheet 7 night 8 larger text.

## Data
No account, ads or purchases. The hand, the score and settings stay on the device; copy and restore as text. Builds with configuration send the shared anonymous usage statistics (switch in the Menu).

## Not doing
Coins, betting, streaks, a clock, online play, a daily that can be missed.

## Known limits
iPhone only on Apple; on tablets the page is a phone page. A hand that is over cannot be taken back. VoiceOver and TalkBack: not tried; every card and ticket is a button with a name, and the table has a spoken summary.
