# Night Train Durak

Durak for one person against one to three computer players, played on the little folding table of a night-train compartment. Store name **Durak Offline: Night Train**; on the phone **Night Train Durak**; `com.streamentry.nighttraindurak`; idea IR-161. Design, rivals, rules and limits: [DESIGN.md](DESIGN.md).

1.0.0 (1). Engineering build. Not submitted to any store; age fit not validated. Demand not validated.

## What it is
- A 36-card Durak hand: attack, beat or take, throw in, draw back to six. The last one holding cards is the fool. There is no score: each hand you do not lose is a station further, and losing costs a cup of tea for the carriage, never a station.
- The rules you play by are on the Ticket, each a switch with a drawn example: transfer (off at first), only the two neighbours throw in (off), first bout five cards (on). Two, three or four players; three levels (Gentle, Steady, Sharp).
- The punched ticket: all 36 cards on one sheet, the beaten ones punched out. It can be switched off.
- A hint that lifts a card and gives its reason in one sentence, and only a sentence that is true for the cards (a test checks 21,000 of them against the whole deal); "Why?" on the Conductor's card repeats it with the cards. A button shows the last bout again. There is no undo: cards seen cannot be unseen.
- Arrival, at the end of a hand: who is the fool, epaulettes, the station reached, and how the whole deck lay.
- The other players are handed only what a person in their seat has seen (`Rules.view`), never the hand itself.
- No ads, no account, no coins. Plays offline; the hand is saved after every move. The game sends anonymous usage statistics only in store builds that carry the telemetry settings file, and only such a build shows the switch for it on the Ticket (under High contrast). This build carries none: nothing is sent, and there is no switch to see.
- **No notification is sent by this build.** It has no native notification bridge, so nothing is scheduled, nobody is asked for permission, and the Ticket does not show the section "Notes from the conductor". The 44 note lines and their rules are in the code and tested for a later build that carries the bridge.
- **Nothing here was run on a phone or a tablet.** Everything below was measured and looked at on a Windows desktop: headless tests and windowed captures.
- Larger text, high contrast, reduce motion, a four-colour deck, sound and vibration switches. 36 languages are registered; **only English is written**. The other 35 tables are copies of the English one (three kit strings aside) until they are translated.

## Rules as built (after pagat.com, Podkidnoy and Perevodnoy Durak)
- **Deck and deal.** 36 cards, six to ace. Six cards each. The next card is turned up: its suit is trump; it lies under the deck and is drawn last.
- **Who begins.** In the first hand, whoever holds the lowest trump. In every later hand the player on the fool's right attacks the fool; after a draw the lowest trump begins again.
- **Attack and defence.** The attacker leads one card. The defender beats it with a higher card of its suit or with any trump (a trump only with a higher trump).
- **Throwing in.** When every card on the table is beaten, the attackers may add a card of a rank already on the table: the leading attacker first, then the others clockwise from the defender's left (or only the defender's two neighbours, by switch).
- **Limit.** At most six attack cards in a bout, never more than the defender held when it began, and five in the first bout of a hand (by switch). The first bout is the first of the hand whether it is beaten or taken; the bout after it allows six.
- **Beaten.** All beaten and nobody adds: the bout is swept away and the defender attacks next.
- **Taking.** The defender may take instead. The attackers may still add cards of ranks on the table; the defender picks everything up and the player after the defender attacks.
- **Transfer (by switch, off at first).** Before beating anything, the defender may lay a card of the same rank and pass the whole attack on, if the next player holds enough cards. Showing a trump without laying it is not offered.
- **Drawing.** Everybody draws back to six while the deck lasts: the attacker who led first, the defender last.
- **The end.** With the deck gone, a player without cards is out. The last one holding cards is the fool; if nobody holds any, it is a draw. A fool left with sixes as the last attack cards "gets epaulettes".

## How strong the levels are (measured, not claimed)
`tools/measure.gd`, paired deals: every hand is played twice from the same shuffle, once with one seat at the higher level and once with that same seat at the lower level; every other seat plays the lower level both times. 3,000 hands per row, seeds 31000 to 33999, run alone on the build PC (a Windows desktop) on 2027-01-02. "Worse / better" counts the hands in which the seat was the fool only at the higher level, or only at the lower one. The times are the higher level's moves.

| Table | Seat at the higher level: the fool | Same seat, same deals, at the lower level | Worse / better hands | Slowest move | Moves over 50 ms |
| 2 players, Steady among Gentle, 3000 hands | 34.5 % | 51.5 % | 494 / 1005 | 0.2 ms | 0 of 83607 |
| 2 players, Sharp among Steady, 3000 hands | 20.5 % | 40.1 % | 1 / 588 | 19.3 ms | 0 of 78322 |
| 3 players, Steady among Gentle, 3000 hands | 21.6 % | 33.6 % | 405 / 764 | 0.4 ms | 0 of 91703 |
| 3 players, Sharp among Steady, 3000 hands | 13.6 % | 30.8 % | 46 / 563 | 14.3 ms | 0 of 65411 |
| 4 players, Steady among Gentle, 3000 hands | 17.5 % | 25.8 % | 331 / 581 | 0.5 ms | 0 of 80702 |
| 4 players, Sharp among Steady, 3000 hands | 8.5 % | 23.2 % | 40 / 480 | 25.7 ms | 0 of 61691 |
| 2 players, transfer on, Steady among Gentle, 3000 hands | 34.2 % | 48.9 % | 521 / 963 | 0.8 ms | 0 of 84044 |
| 2 players, transfer on, Sharp among Steady, 3000 hands | 21.1 % | 45.7 % | 0 / 736 | 39.0 ms | 0 of 72293 |
| 3 players, transfer on, Steady among Gentle, 3000 hands | 20.8 % | 33.3 % | 384 / 758 | 0.4 ms | 0 of 87300 |
| 3 players, transfer on, Sharp among Steady, 3000 hands | 13.0 % | 32.1 % | 37 / 612 | 18.0 ms | 0 of 61351 |
| 4 players, transfer on, Steady among Gentle, 3000 hands | 14.2 % | 25.5 % | 272 / 610 | 0.8 ms | 0 of 75272 |
| 4 players, transfer on, Sharp among Steady, 3000 hands | 7.6 % | 21.2 % | 37 / 445 | 22.0 ms | 0 of 55667 |

- **Sharp against Steady, three and four players:** in the same seat and deals, Sharp was the fool in 13.6 % of the hands instead of 30.8 % (three players) and in 8.5 % instead of 23.2 % (four players); with transfer on, 13.0 % instead of 32.1 % and 7.6 % instead of 21.2 %. The gain comes from playing the hand out once the deck is gone (`scripts/rollout.gd`); while the deck lasts Sharp still plays as Steady does, apart from a counted lead.
- **Other seeds** (1,500 hands each, three and four players, transfer off, run side by side so without times): from seed 77000, 12.9 % instead of 30.8 % and 8.4 % instead of 22.7 %; from 500000, 12.9 % instead of 30.7 % and 8.6 % instead of 21.7 %; from 912345, 12.4 % instead of 30.1 % and 7.3 % instead of 20.5 %.
- **Speed:** the slowest Sharp move in these 18,000 hands with a Sharp seat took 39.0 ms (two players, transfer on); none of the 394,735 Sharp moves took more than 50 ms. Measured on a desktop; a phone is slower and none was tried. After the player's move every computer move is chosen before the screen shows anything, so two or three slow moves add up.
- The numbers say how the levels compare with each other. How they compare with a person has not been measured.


## Run and test
Godot 4.7.2, GDScript, GL Compatibility. All paths from the repository root.

Mac:
```bash
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --path games/night-train-durak                       # play
tools/run_game_tests.sh games/night-train-durak         # every test, in order
S=$(mktemp -d); HOME=$S $G --path games/night-train-durak --script $PWD/tools/qa_shot.gd -- $S/mid.png mid   # a capture
$G --headless --path games/night-train-durak --script res://tools/measure.gd   # how strong the levels are
```

Windows (Git Bash; Python is `python`; Godot keeps `user://` under `APPDATA`, which the wrappers redirect):
```bash
G=C:/Users/<you>/.../Godot_v4.7.2-stable_win64_console.exe
"$G" --path games/night-train-durak
bash <launch-tools>/wintests.sh games/night-train-durak              # wraps tools/run_game_tests.sh
bash <launch-tools>/shot.sh games/night-train-durak out.png mid      # wraps tools/qa_shot.gd; modes below
```

Capture and QA modes (`main.qa_mode`): `mid`, `hint` (the hint asked), `busy` (a bout of four or more attack cards), `table4` (four players), `hand9`, `hand16`, `hand25` (a large hand under a full table), `win`, `menu`, `menu_end`, `help`, `help_end`, `ticket36`, `arrival`, `coach`, `large`, `contrast`, `four`; `launch` is a first start. The project stretches a layout 375 px wide, so a phone of 414 x 896 shows what `mid 811 375` captures, enlarged.

Tests (`tests/`, each prints `checks=N failures=M`): the four shared gates (`test_contrast`, `test_text_size`, `test_safe_area`, `test_ui_sweep`) unedited, `test_apple_net` from the telemetry kit, `test_rules` and `test_ai` for the rules and the computer players (`test_ai` also checks every hint sentence against the whole deal and that Sharp beats Steady on paired deals at three and four players), and for the screens `test_scene`, `test_flow`, `test_save`, `test_help_sheet`, `test_nudge_rules`, `test_cards`, `test_fit`, `test_release_config`, `test_words`, `test_menu_links`, `test_locales`.

## Making the content
- Everything on the screen is drawn by code: the cards and their court figures (`scripts/cards.gd`, `scripts/courts.gd`: the tea boy, the conductor, the stationmaster), the window, the glasses, the table, the marks (`scripts/icons.gd`) and the pages' drawings (`scripts/page_art.gd`). `tools/card_sheet.gd` puts every face on one sheet to look at (`-- out.png 60` for cards 60 px wide).
- Icon: `python art/make_icon.py` (Pillow) writes `icon.png`, `icon_fg.png`, `icon_bg.png`.
- Text: English lives in `i18n/ui/en.json`. `python tools/i18n_extract.py --write` collects the strings from the scripts and fills missing keys of the other languages with English; `python tools/i18n_build.py` checks every table and builds `i18n/strings.csv`. After translating Chinese, rerun `python tools/make_cjk_fonts.py --sc <Noto Sans SC> --tc <Noto Sans TC>`.
- Fonts: Oswald (titles, card indices) and Commissioner (text), both SIL OFL, with Noto Sans SC/TC subsets for Chinese; licences in `fonts/`.
- Sounds: the kit's six CC0 clips, credits in `assets/sfx/CREDITS.txt`.
- Vendored, never edited here: `scripts/kit/` (`python tools/sync_parlor_kit.py night-train-durak`), `scripts/telemetry/` and `addons/foundry_apple_net/` (`python tools/sync_foundry_telemetry.py night-train-durak`), `scripts/foundry/` and `addons/foundry_review/` (`python tools/sync_foundry_kit.py --review night-train-durak`).
