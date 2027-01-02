# App Store Connect records

Every game here that already has an app record at Apple. **Look here before creating a record or registering a bundle ID:** use
the bundle ID and Apple ID from this table, and do not create a second record.

Read back from the App Store Connect API on 2027-01-01: 106 records, 19 of them created that day as empty placeholders
(marked "new") on the owner's request. Added on 2027-01-02, read in App Store Connect in the
browser: the placeholders Still House, Night Train Durak, Right of Way, Spark & Ore and Twin Frames (marked "new", created that day on the owner's request), and the existing
records of Lemon Court and This Big.

## What a placeholder is

- It holds the name, bundle ID and SKU. It has no build, store text, pictures, privacy answers, price or countries.
- It is **not** permission to submit. Every release gate, hold and title check that applied before still applies.
- The name can change until the first submission, the bundle ID only until the first build is uploaded, the SKU never.
- Placeholder names are not trademark-cleared.

## A new game

1. Bundle ID `com.streamentry.<slug without hyphens>` (`app_id` in `tools/store_catalog/catalog.py`), SKU `<slug>`, primary
   language English (U.S.), full access.
2. Register the bundle ID through the API, create the record in the browser, then add a row here in the same pull request.
3. If Apple says the name is in use, use "Name: What it is", 30 characters at most, and put the same name in `docs/store/`.

## Records

| Folder                   | App Store name                 | Bundle ID                            | Apple ID   | SKU                              |
| ------------------------ | ------------------------------ | ------------------------------------ | ---------- | -------------------------------- |
| `acrostic-notes`         | Acrostic Notes                 | `com.streamentry.acrosticnotes`      | 6841286993 | `acrostic-notes`                 |
| `akari-evening`          | Akari Evening                  | `com.streamentry.akarievening`       | 6840298882 | `streamentry-akari-evening`      |
| `attention-span` (new)   | Attention Span: Merge Puzzle   | `com.streamentry.attentionspan`      | 6854801408 | `attention-span`                 |
| `backgammon-table`       | Backgammon Table: No Ads       | `com.streamentry.backgammontable`    | 6846760683 | `backgammon-table`               |
| `battleship-harbor`      | Battleship Harbor              | `com.streamentry.battleshipharbor`   | 6840298979 | `streamentry-battleship-harbor`  |
| `box-forecast`           | Box Forecast: Shut the Box     | `com.streamentry.boxforecast`        | 6854801957 | `box-forecast`                   |
| `bridge-isles`           | Bridge Isles                   | `com.streamentry.bridgeisles`        | 6840299138 | `streamentry-bridge-isles`       |
| `cage-hearth`            | Cage Hearth                    | `com.streamentry.cagehearth`         | 6840299254 | `streamentry-cage-hearth`        |
| `canasta-table`          | Canasta Table: Offline         | `com.streamentry.canastatable`       | 6846770148 | `canasta-table`                  |
| `chalk-sixty-six`        | Chalk Sixty-Six: Schnapsen     | `com.streamentry.chalksixtysix`      | 6855403704 | `chalk-sixty-six`                |
| `checkers-porch`         | Checkers Porch: Offline        | `com.streamentry.checkersporch`      | 6842455421 | `checkers-porch`                 |
| `chess-puzzles-table`    | Chess Puzzles Table: Offline   | `com.streamentry.chesspuzzlestable`  | 6846772157 | `chess-puzzles-table`            |
| `cluster-clear` (new)    | Cluster Clear: Color Groups    | `com.streamentry.clusterclear`       | 6855365399 | `cluster-clear`                  |
| `codeword-press`         | Codeword Press: Cryptograms    | `com.streamentry.codewordpress`      | 6841287037 | `codeword-press`                 |
| `crazy-eights-table`     | Crazy Eights Table: Offline    | `com.streamentry.crazyeightstable`   | 6846762259 | `crazy-eights-table`             |
| `cribbage-table`         | Cribbage Table: Offline        | `com.streamentry.cribbagetable`      | 6841287356 | `cribbage-table`                 |
| `cutting-room` (new)     | Cutting Room: Merge Puzzle     | `com.streamentry.cuttingroom`        | 6854801437 | `cutting-room`                   |
| `daily-fill-in`          | Daily Fill-In                  | `com.streamentry.dailyfillin`        | 6841286355 | `daily-fill-in`                  |
| `daily-logic-mystery`    | Daily Logic Mystery            | `com.streamentry.dailylogicmystery`  | 6841286640 | `daily-logic-mystery`            |
| `difficult-guest`        | The Difficult Guest            | `com.streamentry.difficultguest`     | 6842236601 | `difficult-guest`                |
| `domino-quilt` (new)     | Domino Quilt: Domino Puzzle    | `com.streamentry.dominoquilt`        | 6854801870 | `domino-quilt`                   |
| `dominoes-table`         | Dominoes Table: Offline        | `com.streamentry.dominoestable`      | 6846755596 | `dominoes-table`                 |
| `dust-and-gold`          | Dust & Gold: Quiet Garden      | `com.streamentry.dustandgold`        | 6842234830 | `dust-and-gold`                  |
| `empty-boat`             | Empty Boat: River Run          | `com.streamentry.emptyboat`          | 6842235613 | `empty-boat`                     |
| `euchre-table`           | Euchre Table: Offline          | `com.streamentry.euchretable`        | 6846702721 | `euchre-table`                   |
| `evergrove`              | Mosselora                      | `com.streamentry.evergrove`          | 6838015597 | `GF-EVERGROVE-IOS-20261122`      |
| `every-field-once` | Every Field Once: Road Puzzle | `com.streamentry.everyfieldonce` | 6855219764 | `every-field-once` |
| `farkle-table`           | Farkle Table                   | `com.streamentry.farkletable`        | 6841286740 | `farkle-table`                   |
| `four-in-a-row-table`    | Four in a Row Table: Offline   | `com.streamentry.fourinarowtable`    | 6846748381 | `four-in-a-row-table`            |
| `freecell-table`         | FreeCell Table: No Ads         | `com.streamentry.freecelltable`      | 6846711531 | `freecell-table`                 |
| `futoshiki-terrace`      | Futoshiki Terrace              | `com.streamentry.futoshikiterrace`   | 6840299005 | `streamentry-futoshiki-terrace`  |
| `gateless-gate`          | Gateless Gate: Koan Rooms      | `com.streamentry.gatelessgate`       | 6842235626 | `gateless-gate`                  |
| `gin-rummy-table`        | Gin Rummy Table: No Ads        | `com.streamentry.ginrummytable`      | 6846735723 | `gin-rummy-table`                |
| `good-eye`               | Good Eye: Split the Shape      | `com.streamentry.goodeye`            | 6840299682 | `streamentry-good-eye`           |
| `goodnight-row`          | Goodnight Row: Lights Out      | `com.streamentry.goodnightrow`       | 6855176633 | `goodnight-row`                  |
| `hanafuda-garden`        | Hanafuda Garden                | `com.streamentry.hanafudagarden`     | 6841286913 | `hanafuda-garden`                |
| `hearts-table`           | Hearts Table: Offline          | `com.streamentry.heartstable`        | 6846689784 | `hearts-table`                   |
| `heat-run` (new)         | Heat Run: Caper Merge Puzzle   | `com.streamentry.heatrun`            | 6854801530 | `heat-run`                       |
| `hidato-walk`            | Hidato Walk                    | `com.streamentry.hidatowalk`         | 6840299321 | `streamentry-hidato-walk`        |
| `hitori-grove`           | Hitori Grove                   | `com.streamentry.hitorigrove`        | 6840299337 | `streamentry-hitori-grove`       |
| `hopstitch`              | Hopstitch: Chinese Checkers    | `com.streamentry.hopstitch`          | 6853948196 | `hopstitch`                      |
| `kakuro-compass`         | Kakuro Compass: Offline        | `com.streamentry.kakurocompass`      | 6840299757 | `streamentry-kakuro-compass`     |
| `karma-ripples`          | Ripples: Cause and Effect      | `com.streamentry.karmaripples`       | 6842236104 | `karma-ripples`                  |
| `killer-sudoku-table`    | Killer Sudoku Table: Offline   | `com.streamentry.killersudokutable`  | 6846775022 | `killer-sudoku-table`            |
| `kropki-pairs`           | Kropki Pairs                   | `com.streamentry.kropkipairs`        | 6840299344 | `streamentry-kropki-pairs`       |
| `kuromasu-windows`       | Kuromasu Windows               | `com.streamentry.kuromasuwindows`    | 6840299733 | `streamentry-kuromasu-windows`   |
| `lacquer-river`          | Lacquer River: Chinese Chess   | `com.streamentry.lacquerriver`       | 6854219131 | `lacquer-river`                  |
| `ledger-math`            | Math Crossword Puzzle: Ledger  | `com.streamentry.ledgermath`         | 6842456006 | `ledger-math`                    |
| `lemon-court`            | Lemon Court: Rummy Tiles       | `com.streamentry.lemoncourt`         | 6854811459 | `lemon-court`                    |
| `long-acre`              | Long Acre: Dots and Boxes      | `com.streamentry.longacre`           | 6852078164 | `long-acre`                      |
| `loop-lantern`           | Loop Lantern                   | `com.streamentry.looplantern`        | 6840299895 | `streamentry-loop-lantern`       |
| `made-by-hand` (new)     | Made by Hand: Merge Puzzle     | `com.streamentry.madebyhand`         | 6854801810 | `made-by-hand`                   |
| `mancala-shore`          | Mancala Shore: Offline         | `com.streamentry.mancalashore`       | 6842456921 | `mancala-shore`                  |
| `marble-fork` (new)      | Marble Fork: Peg Solitaire     | `com.streamentry.marblefork`         | 6854802047 | `marble-fork`                    |
| `matchstick-post` (new)  | Matchstick Post: Math Puzzle   | `com.streamentry.matchstickpost`     | 6854801996 | `matchstick-post`                |
| `millpond`               | Millpond: Nine Men's Morris    | `com.streamentry.millpond`           | 6853948540 | `millpond`                       |
| `mind-the-piano`         | Mind the Piano: Slide Puzzle   | `com.streamentry.mindthepiano`       | 6854301839 | `mind-the-piano`                 |
| `mine-sweep-table`       | Minesweeper Table: No Ads      | `com.streamentry.minesweeptable`     | 6846751544 | `mine-sweep-table`               |
| `monsoon-arcology`       | Monsoon Arcology               | `com.streamentry.monsoonarcology`    | 6840933359 | `GF-MONSOONARCOLOGY-IOS`         |
| `night-train-durak` (new) | Durak Offline: Night Train     | `com.streamentry.nighttraindurak`    | 6855338153 | `night-train-durak`              |
| `nonogram-canvas`        | Nonogram Canvas: Offline       | `com.streamentry.nonogramcanvas`     | 6840299854 | `streamentry-nonogram-canvas`    |
| `note-and-dissolve`      | Note & Dissolve                | `com.streamentry.noteanddissolve`    | 6842235354 | `note-and-dissolve`              |
| `number-pyramid`         | Number Pyramid: Sum Stack      | `com.streamentry.numberpyramid`      | 6840300200 | `streamentry-number-pyramid`     |
| `numberlink-paths`       | Numberlink Paths               | `com.streamentry.numberlinkpaths`    | 6840300222 | `streamentry-numberlink-paths`   |
| `nurikabe-bay`           | Nurikabe Bay                   | `com.streamentry.nurikabebay`        | 6840300266 | `streamentry-nurikabe-bay`       |
| `odd-bloom`              | Odd Bloom                      | `com.streamentry.oddbloom`           | 6840300322 | `streamentry-odd-bloom`          |
| `one-path`               | One Path: Graph Puzzles        | `com.streamentry.onepath`            | 6840300553 | `streamentry-one-path`           |
| `orbit-decay`            | Orbit Decay: Merge Lab         | `com.streamentry.orbitdecay`         | 6840933243 | `GF-ORBITDECAY-IOS`              |
| `persimmon-go`           | Persimmon Go: 9x9 Board Game   | `com.streamentry.persimmongo`        | 6853947627 | `persimmon-go`                   |
| `phrasebridge` (new)     | Phrasebridge: Word Chain       | `com.streamentry.phrasebridge`       | 6854802206 | `phrasebridge`                   |
| `phraseframe` (new)      | Phraseframe: Rebus Puzzles     | `com.streamentry.phraseframe`        | 6854802095 | `phraseframe`                    |
| `pinochle-parlor`        | Pinochle Parlor: Offline       | `com.streamentry.pinochleparlor`     | 6841287404 | `pinochle-parlor`                |
| `pipe-garden`            | Pipe Garden: Flow Tiles        | `com.streamentry.pipegarden`         | 6840300307 | `streamentry-pipe-garden`        |
| `pneuma`                 | Pneuma: Paper Kite             | `com.streamentry.pneuma`             | 6842235142 | `pneuma`                         |
| `pocket-atlas` (new)     | Pocket Atlas: Offline Puzzles  | `com.streamentry.pocketatlas`        | 6854800355 | `pocket-atlas`                   |
| `porcelain-studio` (new) | Porcelain Studio               | `com.streamentry.porcelainstudio`    | 6854798026 | `porcelain-studio`               |
| `prop-and-cop`           | Solo Whist: Prop & Cop         | `com.streamentry.propandcop`         | 6854955651 | `prop-and-cop`                   |
| `pumpkin-cellar`         | Pumpkin Cellar: Push Puzzle    | `com.streamentry.pumpkincellar`      | 6854992104 | `pumpkin-cellar`                 |
| `puffin-pier`            | Puffin Pier: Air Hockey        | `com.streamentry.puffinpier`         | 6854577346 | `puffin-pier`                    |
| `pyramid-table`          | Pyramid Table: Solitaire       | `com.streamentry.pyramidtable`       | 6846721044 | `pyramid-table`                  |
| `quiet-camp`             | Quiet Camp                     | `com.streamentry.quietcamp`          | 6840300702 | `streamentry-quiet-camp`         |
| `quiet-shot`             | Quiet Shot                     | `com.streamentry.quietshot`          | 6840300705 | `streamentry-quiet-shot`         |
| `rain-garden` (new)      | Rain Garden: Draw Water Puzzle | `com.streamentry.raingarden`         | 6854800471 | `rain-garden`                    |
| `renzoku-meadow`         | Renzoku Meadow                 | `com.streamentry.renzokumeadow`      | 6840300821 | `streamentry-renzoku-meadow`     |
| `reversi-table`          | Reversi Table: Offline         | `com.streamentry.reversitable`       | 6851992769 | `reversi-table`                  |
| `ricochet-cove` (new)    | Ricochet Cove                  | `com.streamentry.ricochetcove`       | 6854800729 | `ricochet-cove`                  |
| `right-of-way` (new)     | Right of Way: Merge Puzzle     | `com.streamentry.rightofway`         | 6855340842 | `right-of-way`                   |
| `ripple-rooms`           | Ripple Rooms                   | `com.streamentry.ripplerooms`        | 6840300629 | `streamentry-ripple-rooms`       |
| `rooftop-two`            | Big 2 Offline: Rooftop Two     | `com.streamentry.rooftoptwo`         | 6855036684 | `rooftop-two`                    |
| `second-arrow`           | The Second Arrow               | `com.streamentry.secondarrow`        | 6842235097 | `second-arrow`                   |
| `shikaku-garden`         | Shikaku Garden: Box Logic      | `com.streamentry.shikakugarden`      | 6840299526 | `streamentry-shikaku-garden`     |
| `sixgate`                | Sixgate: Ludo                  | `com.streamentry.sixgate`            | 6854563361 | `sixgate`                        |
| `skyline-steps`          | Skyline Steps                  | `com.streamentry.skylinesteps`       | 6840300869 | `streamentry-skyline-steps`      |
| `sliding-tiles`          | Sliding Tiles: Quiet Slide     | `com.streamentry.slidingtiles`       | 6840301246 | `streamentry-sliding-tiles`      |
| `slowstep`               | Slowstep: Ink Walks            | `com.streamentry.slowstep`           | 6842236429 | `slowstep`                       |
| `spades-table`           | Spades Table: Offline          | `com.streamentry.spadestable`        | 6846689756 | `spades-table`                   |
| `spark-and-ore` (new)    | Spark & Ore                    | `com.streamentry.sparkandore`        | 6855340873 | `spark-and-ore`                  |
| `star-atlas`             | Star Atlas: Queens Puzzle      | `com.streamentry.staratlas`          | 6840301027 | `streamentry-star-atlas`         |
| `stickwright` (new)      | Stickwright: Matchstick Puzzle | `com.streamentry.stickwright`        | 6854802246 | `stickwright`                    |
| `still-house` (new)      | Still House: Heyawake Puzzle   | `com.streamentry.stillhouse`         | 6855338135 | `still-house`                    |
| `stillness-detective`    | Stillness Detective            | `com.streamentry.stillnessdetective` | 6842236316 | `stillness-detective`            |
| `stomplands`             | Stomplands                     | `com.streamentry.stomplands`         | 6840933609 | `GF-STOMPLANDS-IOS`              |
| `stone-passage` (new)    | Stone Passage                  | `com.streamentry.stonepassage`       | 6854800824 | `stone-passage`                  |
| `takuzu-lab`             | Takuzu Lab: Binary Puzzle      | `com.streamentry.takuzulab`          | 6840301583 | `streamentry-takuzu-lab`         |
| `tangram-atelier`        | Tangram Atelier: Shape Puzzle  | `com.streamentry.tangramatelier`     | 6842456618 | `tangram-atelier`                |
| `ten-pair-table`         | Ten Pair: Offline              | `com.streamentry.tenpairtable`       | 6846759209 | `ten-pair-table`                 |
| `thermometer-studio`     | Thermometer Studio             | `com.streamentry.thermometerstudio`  | 6840301650 | `streamentry-thermometer-studio` |
| `this-big`               | This Big: Liar's Dice          | `com.streamentry.thisbig`            | 6854832961 | `com.streamentry.thisbig`        |
| `tile-relay` (new)       | Tile Relay: Mahjong Connect    | `com.streamentry.tilerelay`          | 6854802453 | `tile-relay`                     |
| `tripeaks-table`         | TriPeaks Table: Offline        | `com.streamentry.tripeakstable`      | 6846724131 | `tripeaks-table`                 |
| `turncoat-shogi`         | Turncoat Shogi: Japanese Chess | `com.streamentry.turncoatshogi`      | 6854015651 | `turncoat-shogi`                 |
| `twin-frames` (new)      | Twin Frames                    | `com.streamentry.twinframes`         | 6855340675 | `twin-frames`                    |
| `twin-target` (new)      | Twin Target: Number Puzzle     | `com.streamentry.twintarget`         | 6854802602 | `twin-target`                    |
| `unfollow`               | UNFOLLOW: Let Them Go          | `com.streamentry.unfollow`           | 6840959152 | `unfollow`                       |
| `vowel-garden`           | Vowel Garden                   | `com.streamentry.vowelgarden`        | 6840301785 | `streamentry-vowel-garden`       |
| `wake-the-cat`           | Wake the Cat: Mirror Puzzle    | `com.streamentry.wakethecat`         | 6854855551 | `wake-the-cat`                   |
| `whimwood` (new)         | Whimwood: Wooden Jigsaws       | `com.streamentry.whimwood`           | 6854802708 | `whimwood`                       |
| `word-ladder-lane`       | Word Ladder Lane               | `com.streamentry.wordladderlane`     | 6840301964 | `streamentry-word-ladder-lane`   |
| `word-search-shores`     | Large Print Word Search Shores | `com.streamentry.wordsearchshores`   | 6840302076 | `streamentry-word-search-shores` |
| `word-square-studio`     | Word Square Studio             | `com.streamentry.wordsquarestudio`   | 6840301933 | `streamentry-word-square-studio` |
| `yatzy-veranda`          | Yatzy Veranda: Offline         | `com.streamentry.yatzyveranda`       | 6842456089 | `yatzy-veranda`                  |
| `queen-and-cover`        | Carrom Offline: Queen & Cover  | `com.streamentry.queenandcover`      | 6855067360 | `queen-and-cover`                |
| `half-turn`              | Half Turn: Galaxies Puzzle     | `com.streamentry.halfturn`           | 6855162114 | `half-turn`                      |

- `cluster-clear` was added to this table on 2027-01-02 from the local working list of that day's placeholders; the record was not read back in App Store Connect (signed out). The store text names the game "Cluster Clear: Sea Glass": rename the record before the first submission.

## No record yet

None on 2027-01-02.

## Notes

- **Twin Target** also had a note to clear the title and pass the play test before a record is created. Its placeholder was made
  on 2027-01-01 before that note was seen. The note still blocks any build upload or submission.
- `domino-quilt`, `marble-fork`, `matchstick-post`, `phrasebridge`, `phraseframe`, `stickwright`, `tile-relay` and
  `twin-target` are research games without export presets. When one gets presets, use the bundle ID above.
- **Right of Way, Spark & Ore and Twin Frames:** the owner approved creating their placeholders on 2027-01-02. The titles are not
  trademark-cleared, and the holds in `store/release-status.csv` still block any build upload or submission. "Right of Way" alone is in
  use by another developer, so the record carries a longer name than `docs/store/en-US.json`.
- "Pocket Atlas" and "Rain Garden" are in use by other developers, so those records carry a longer name than `docs/store/en-US.json`.
  Change the store text before the first submission. The names of the four merge prototypes are longer too.
