# Chalk Sixty-Six: engine issues seen from the screens

Kept by the screens agent, 2027-01-02. The rules engine (`scripts/rules.gd`, `deal.gd`, `seat_view.gd`, `ai.gd`, `endgame.gd`, `hint.gd`, `tally.gd`) is the rules agent's; nothing in it was changed by the screens agent.

**After the independent review (2027-01-02), one agent owns all files.** Changed in the engine then: `rules.gd` (an uncalled 66 counts for nothing, see RULES-NOTES.md), `endgame.gd` and `ai.gd` (the exact search knows which side must call 66 itself), `deal.gd` (`fingerprint`). Point 2 below is answered: the check is `Bout.follows_from_pack` (the hand is dealt again from its seed and replayed through `Rules.apply`; the result must equal the saved state). It lives in `bout.gd` because it needs nothing the engine does not already offer.

## Bugs

None found. Through the screens the engine played two whole Bummerls by taps (`tests/test_flow.gd`), 300 hands of hinted moves (`tests/test_help_sheet.gd`) and the hands of 3,000 random taps (`tests/test_ui_sweep.gd`) without a refused computer move (`bout.gd` logs one if it happens) or a script error.

## Things the API block does not say, which the screens had to find out

1. **A hand can be over with a card still led.** When a marriage is shown and the hand ends with it (`"claim": true`, or the seat's `auto_claim` with 66 reached), `phase` is `"over"` and `lead_card` stays at the led card: it is in no hand and in no pile. The screens show it in the trick area (`table.gd`, `arrange`), and the save check counts it (`bout.gd`, `_hand_ok`). Worth a line in the API block.
2. **No function says whether a state read from a file is sound.** The screens carry their own check (`Bout.accepts`): types, every card in exactly one place, and the pack equal to `Deal.shuffle(seed)`. A `Rules.is_sound(state)` kept next to the rules would be the better home.
3. **Hint sentences.** Two master sentences put a card's name in the middle of a sentence (`exchange`, `sure_trick`); the screens reworded them so the name stands at an end (`scripts/reasons.gd`). `exact_win` and `exact_least_loss` got a second sentence for one game point. The facts are unchanged.
4. **Extra keys.** The screens add `"written"` and `"counted"` (booleans) to a finished hand's state so that it is scored and counted once across restarts. The engine ignores them; `Deal.report` and `Rules.hand_result` still work on such a state.
