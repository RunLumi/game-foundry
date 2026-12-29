# Gin Rummy Table

Offline Godot 4.7.2 / GDScript Gin Rummy for one player against a computer opponent with three levels. Seeded hands, unlimited undo inside your own turn, hints that explain themselves. No account, ads, payments or gambling; first-party usage telemetry only (app opens, sessions, active days; switch in Settings).

## Rules as built
- 52 cards, 10 each, one upcard starts the discard pile, 31 in the stock. Odd hand numbers start with you, even numbers with the computer. A hand number always gives the same deal.
- Each turn: draw the stock top or the top discard, then discard one card. You may not discard the card you just took from the pile.
- Groups: a set is 3 or 4 cards of one rank; a run is 3 or more of one suit in a row. Aces are low (A-2-3 is a run, Q-K-A is not). Cards outside groups are deadwood: ace 1, 2-10 face value, J Q K 10. The best grouping is found for you.
- Knock when the 10 cards you keep carry 10 or fewer deadwood points. Zero deadwood is gin.
- Scoring: knock scores the difference when yours is lower. Gin scores 25 plus the other hand's deadwood (no layoffs against gin). If the defender ends equal or lower (after laying off cards onto your groups), that is an undercut: they score 25 plus the difference. First to 100 wins the game.
- The hand is a draw (no score) when the stock falls to two cards.
- House simplifications: no first-turn pass round, no "big gin", no box or line bonuses, layoffs are applied automatically.

- **Play the computer's cards:** after a hand the same deal can be played again with the two hands changed over and the same stock. It does not count for the game or the record.

## Computer opponent
`scripts/ai.gd`, three levels. Each sees only its own cards, the discard pile and which cards you took from it (`tests/test_fair.gd` changes everything else and gets the same moves). The deck is shuffled before the level plays any part.

| Level | Draws | Discards | Knocks |
| --- | --- | --- | --- |
| Gentle | takes an upcard for a set, leaves runs | the card that leaves the least deadwood | not while more than 19 cards are in the stock, except gin |
| Steady | takes an upcard that joins a group | weighs deadwood against cards that can still become groups | at 4 or less early, 7 midway, 10 late |
| Sharp | also takes a low card that lets it knock at once | also avoids cards that fit what you took | at 10 or less early, 6, then 4 late |

Measured on the same deals from both seats (`tests/test_levels.gd`, `test_levels_sharp.gd`): Steady beats Gentle by 6.2 points a hand (400 deals, standard error 0.7), Sharp beats Steady by 2.0 (600 deals, 0.5). Gin is a game of luck: Sharp wins only about 51% of hands against Steady, by more points. New players start at Gentle; saves of 1.0 continue at Steady, the closest to the old computer.

## Languages
76, chosen in the menu. `i18n/ui/en.json` is the source; after a change run `python3 tools/i18n_build.py`, then `tools/make_cjk_fonts.py` for Chinese. All translations are machine drafts, native review pending.

## Copy voice
Short, plain and adult. The status line holds at most 10 words. No exclamation marks and no praise for routine moves.

## QA modes
`tools/qa_shot.gd` modes: `launch, mid, ready, knock, gin, swap, swapped, win, menu, help, language`.

## Tests
`bash tools/run_game_tests.sh games/gin-rummy-table`

## Icon
`icon.png` is the live store icon; it changes only by the owner's decision.
