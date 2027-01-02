# runlumi.app/games: search and AI-answer re-check, 2027-01-02

Second measurement after the 2026-12-19 baseline ([games-site-search-baseline-2026-12-19.md](games-site-search-baseline-2026-12-19.md)).
Source: the agent's web-search tool (US, standard mode), one search per query. This is **not** Google or Bing rank data.
"Cited" means the tool's AI-written answer named runlumi.app. Nothing here measures traffic, demand or installs.

## 1. The six baseline queries

| Query | Returned? | Cited? | What filled the results | 2026-12-19 |
| --- | --- | --- | --- | --- |
| cribbage offline app no ads | no | no | App Store listings only (about 17) | no / no, App Store listings only |
| kakuro offline app | no | no | App Store and Microsoft Store listings (4) | no / no, App Store and Microsoft Store listings |
| backgammon offline app no ads | no | no | App Store listings only (about 16) | no / no, App Store listings only |
| large print word search app offline | no | no | App Store listings, one APK mirror | no / no, App Store listings, one APK mirror |
| Streamentry Puzzles games | no | no | Generic puzzle-genre pages (Steam group, itch.io, Wikipedia); answer said the name was not found | no / no, generic pages; name not found |
| runlumi.app games | no | no | Unrelated "Lumi" developers and App Store genre pages; answer found nothing from the domain | no / no, unrelated "Lumi" developers |

## 2. Game primary queries (en-US, from `games/*/docs/discovery.json`)

118 distinct queries (the task brief expected about 26; the repo now has many more games). The first slug that uses a query is shown. Each was searched once; results were collected by subagents running the same tool, and their counts were checked against the saved result files.

| Game slug | Query | Returned? | Cited? | What filled the results |
| --- | --- | --- | --- | --- |
| acrostic-notes | acrostic puzzles | no | no | Wikipedia, puzzle sites (Acrostics.org, Puzzle Baron), how-to articles |
| akari-evening | akari light up puzzle | no | no | Wikipedia, App Store and Microsoft/Xbox app listings, puzzle guides |
| attention-span | noise decay merge puzzle | no | no | arXiv/ML model-merging paper and unrelated noise-reduction pages; no puzzle game results |
| backgammon-table | backgammon offline | no | no | App Store and Google Play listings, F-Droid, Microsoft Store, review roundups |
| backgammon-table | backgammon no ads | no | no | App Store listings plus developer, ModDB, itch.io and bgammon pages |
| battleship-harbor | battleship solitaire puzzles | no | no | Wikipedia, publisher book pages, app listings, puzzle sites |
| box-forecast | shut the box | no | no | Wikipedia, rules sites, board-game retailers, BoardGameArena, educational math pages |
| bridge-isles | hashi bridges puzzles | no | no | Wikipedia, puzzle sites, printable PDFs, App Store and Steam listings |
| cage-hearth | calcudoku | no | no | App Store listings, puzzle sites (Puzzlemix, Puzzle Baron, KrazyDad), explainer pages |
| canasta-table | canasta offline | no | no | App Store and app-aggregator listings, blog roundups |
| checkers-porch | checkers offline | no | no | App Store and Google Play listings, Chrome extensions, BlueStacks/emulator pages |
| checkers-porch | checkers 2 player | no | no | Browser game portals, App Store and Microsoft Store listings, rules pages |
| chess-puzzles-table | chess puzzles offline | no | no | App Store and Google Play listings, F-Droid, GitHub, teacher resource site |
| codeword-press | codeword puzzle | no | no | puzzle publisher sites, dictionary and app listings, definition pages |
| crazy-eights-table | crazy eights | no | no | rules sites (gamerules, Bicycle, Wikipedia), one App Store listing, family/education pages |
| crazy-eights-table | crazy eights offline | no | no | App Store listings, Chrome Web Store, emulator sites |
| cribbage-table | cribbage offline | no | no | App Store listings, Steam, Microsoft Store, emulator and aggregator sites |
| cutting-room | film merge puzzle | no | no | merge game listings, trivia sites, NPR; mixed meanings |
| daily-fill-in | fill in puzzles | no | no | Wikipedia, dictionary/puzzle sites, app store listings, printable-worksheet sites |
| daily-logic-mystery | logic grid mysteries | no | no | Puzzle book publishers and retailers, Etsy, educational PDFs, academic articles |
| difficult-guest | tea stall story game | no | no | itch.io pages and posts, Steam, GOG, Epic Games Store, RAWG |
| dominoes-table | dominoes offline | no | no | App Store and Play listings, emulator pages |
| dust-and-gold | tile garden puzzle offline | no | no | App Store and Google Play listings (tile-match and garden games), BlueStacks pages |
| empty-boat | calm boat steering game | no | no | itch.io and Steam pages, RAWG, App Store listings |
| euchre-table | euchre offline | no | no | App Store listings, emulator sites, aggregator pages |
| every-field-once | loop logic puzzle | no | no | itch.io game, programming course pages, logic puzzle pages; mixed meanings |
| farkle-table | farkle dice game | no | no | Wikipedia, rules sites (gamerules, gameonfamily, officialgamerules), BoardGameArena, Micro |
| four-in-a-row-table | four in a row offline | no | no | App Store listings and one browser game site |
| freecell-table | freecell no ads | no | no | App Store listings, Microsoft Store, itch.io, publisher help and forum pages |
| freecell-table | freecell offline | no | no | app listings, vendor sites, low-quality blog pages |
| futoshiki-terrace | futoshiki number puzzles | no | no | Wikipedia, puzzle sites (Puzzle Baron, Brainbashers), app store listings, printable sets,  |
| gateless-gate | koan paradox puzzle | no | no | Zen and academic essays, Wikipedia, dictionary pages, blogs |
| gin-rummy-table | gin rummy no ads | no | no | App Store listings only |
| gin-rummy-table | gin rummy offline | no | no | App Store and Play listings, third-party aggregator roundup |
| good-eye | shape cutting puzzle | no | no | kids' worksheets, MathsIsFun, Scholastic, Snipperclips paper, itch.io and 3D-print pages;  |
| goodnight-row | lights out puzzle | no | no | Wikipedia, Wolfram, university and math pages, free online versions |
| half-turn | galaxies puzzle | no | no | Educational science pages (ASU, NASA), Simon Tatham puzzle docs, science news articles |
| hanafuda-garden | hanafuda koi koi | no | no | Wikipedia, game listings, rules and shop sites |
| hearts-table | hearts offline | no | no | App Store listings, BlueStacks pages, Netflix help page, Snap package, similarweb pages |
| heat-run | patrol merge puzzle | no | no | Merge-game store listings, PlayStation Store, itch.io, unrelated wiki and GitLab pages |
| hidato-walk | hidato number puzzles | no | no | Wikipedia, book retailers, puzzle sites, printable worksheets |
| hitori-grove | hitori number puzzles | no | no | Wikipedia, puzzle sites, app listings, math research pages |
| hopstitch | chinese checkers offline | no | no | App Store and Microsoft Store listings, itch.io, BoardGameArena, personal game pages |
| kakuro-compass | kakuro offline | no | no | App Store and Microsoft Store listings, Wolfram, LOGIQA site |
| karma-ripples | cause and effect puzzle | no | no | Quanta Magazine, trivia quizzes, teacher and classroom resources, course material |
| killer-sudoku-table | killer sudoku offline | no | no | App Store, Play listing via AppBrain, Steam, Microsoft Store |
| kropki-pairs | kropki | no | no | Polish-language dictionary and idiom pages, Dot Day articles, unrelated products; no Kropk |
| kuromasu-windows | kuromasu puzzles | no | no | Wikipedia, App Store listings, puzzle sites, Leiden thesis |
| lacquer-river | chinese chess offline | no | no | App Store listings, Steam, Microsoft Store, GOG, Snap Store |
| ledger-math | math crossword puzzles | no | no | teacher worksheet sites, user-made crossword site |
| lemon-court | rummy tiles | no | no | Wikipedia (Rummikub), rules sites, App Store and Microsoft Store listings, retailer pages |
| long-acre | dots and boxes offline | no | no | App Store listings, Board Game Arena, Wolfram, Wikipedia |
| loop-lantern | slitherlink puzzles | no | no | Wikipedia, puzzle sites (Puzzlemix, KrazyDad, Brainbashers), Conceptis app listing, books |
| made-by-hand | spot fake merge puzzle | no | no | spot-the-difference Wikipedia pages, Eyewire wiki, merge games; no direct match |
| mancala-shore | mancala offline | no | no | App Store listings, Google Play/Cafe Bazaar pages, Chrome Web Store, BlueStacks, web apps |
| mancala-shore | mancala offline 2 player | no | no | App Store listings, Nintendo pages, itch.io, skich.app |
| millpond | nine mens morris offline | no | no | App Store listings, Microsoft Store, itch.io, Chrome Web Store, aggregators |
| mind-the-piano | klotski | no | no | Wikipedia, GitHub projects, GNOME and package pages, TV Tropes |
| mine-sweep-table | minesweeper no ads | no | no | App Store, Google Play, F-Droid, Microsoft Store and SourceForge listings of ad-free mines |
| mine-sweep-table | minesweeper offline | no | no | App Store, F-Droid, Chrome Web Store, itch.io, emulator sites |
| monsoon-arcology | plant merge puzzle offline | no | no | App Store and Google Play listings |
| nonogram-canvas | nonogram no ads | no | no | F-Droid, Chrome Web Store, App Store listings |
| nonogram-canvas | nonogram offline | no | no | App Store listings, F-Droid, itch.io, a Python solver package |
| note-and-dissolve | mindful labeling game | no | no | Clinical and education handouts, meditation apps, podcasts, university pages |
| number-pyramid | number pyramid puzzles | no | no | Teacher and worksheet sites, puzzle sites, App Store listing, magazine sellers |
| numberlink-paths | connect the dots puzzle | no | no | Wikipedia, education and worksheet sites, one app listing |
| nurikabe-bay | nurikabe puzzles | no | no | Wikipedia, puzzle sites (Puzzlemix, puzzazz, Conceptis), App Store and Steam listings, aca |
| odd-bloom | spot the odd one out puzzles | no | no | Quiz and trivia sites, news and aggregator articles, Psychology Today, teacher resources |
| one-path | one line puzzle | no | no | App Store, TapTap, Poki and CrazyGames game pages, riddle and coding articles |
| orbit-decay | orbital merge puzzle | no | no | App Store and browser game sites, mostly planet-merge games |
| persimmon-go | go board game | no | no | Wikipedia and encyclopedia pages on Go, Wolfram and university pages, Steam listing. One r |
| pinochle-parlor | pinochle offline | no | no | App Store and Microsoft Store listings, Arkadium browser game |
| pipe-garden | pipe connecting puzzles | no | no | Wikipedia, game listings, academic paper (IEICE), puzzle sites |
| pneuma | paper kite glide game | no | no | Steam, Xbox, itch.io and browser game pages, kite-building pages |
| pocket-atlas | offline mini games | no | no | App Store and Google Play listings of offline mini-game collections, BlueStacks pages, Giz |
| porcelain-studio | pottery pattern puzzle | no | no | Archaeology education pages, museum PDFs, jigsaw and product sellers |
| puffin-pier | air hockey 2 player offline | no | no | App Store listings, itch.io, Nintendo Switch store page |
| pumpkin-cellar | push box puzzle | no | no | Sokoban Wikipedia and MathWorld, App Store, Steam, Nintendo, itch.io |
| pyramid-table | pyramid solitaire offline | no | no | App Store and Google Play listings, Microsoft Store, Chrome Web Store, MobyGames and revie |
| queen-and-cover | carrom offline | no | no | App Store listings, emulator sites, browser game pages |
| quiet-camp | tents and trees puzzle | no | no | Puzzle sites (Simon Tatham, Brainbashers, Transum, Puzzle Genius), Microsoft Store, itch.i |
| quiet-shot | ricochet puzzle | no | no | Ricochet Robots Wikipedia and board game sites, App Store listings, arcade sites |
| rain-garden | draw water puzzle | no | no | App Store and itch.io game pages, browser puzzle sites, drawing tutorials, school and educ |
| renzoku-meadow | renzoku puzzles | no | no | App Store listing, puzzle help pages, Sporcle, Wikipedia-style references |
| reversi-table | reversi offline | no | no | App Store and Microsoft Store listings, Wikipedia, web app, PyPI |
| ricochet-cove | circular brick breaker | no | no | construction and masonry tool pages only; no game results |
| right-of-way | axis vehicle merge puzzle | no | no | CrazyGames and itch.io merge games, Kotaku and Drifted reviews, Skich; no exact match foun |
| ripple-rooms | ripple effect puzzles | no | no | Wikipedia, App Store listings, krazydad, solver code repos |
| rooftop-two | big two card game offline | no | no | App Store listings only |
| second-arrow | calm arrow tap game | no | no | App Store and Play-style listings, BlueStacks and TapTap pages |
| shikaku-garden | shikaku rectangle puzzles | no | no | Wikipedia, Nikoli, App Store and Google Play listings, itch.io, puzzle sites, academic pap |
| sixgate | ludo offline no ads | no | no | App Store listings with ad and price claims, a few unrelated sites |
| skyline-steps | skyscraper logic puzzles | no | no | Puzzle sites (Puzzlemix, Brainbashers, Puzzle Baron), teacher resources, App Store listing |
| sliding-tiles | 15 puzzle | no | no | Wikipedia, math and solver sites, app listings |
| slowstep | ink painting walking game | no | no | itch.io, Steam and Mobygames pages for ink-themed platformers and walking games; no exact  |
| spades-table | spades offline | no | no | App Store and Google Play listings, itch.io, emulator sites, 2018 roundup |
| spark-and-ore | element reaction merge puzzle | no | no | Steam, App Store listings, CrazyGames |
| star-atlas | queens puzzle | no | no | Wikipedia, app listings, fan wikis, puzzle sites |
| still-house | heyawake | no | no | Wikipedia, Nikoli and puzzle sites, App Store, Microsoft Store and Xbox listings, academic |
| stillness-detective | quiet room clue mystery | no | no | Escape-game and Hitman guide pages, Wikipedia disambiguation, generic blog pages |
| stomplands | city giant merge puzzle | no | no | App Store and CrazyGames listings; no title named City Giant found |
| stone-passage | rolling block puzzle | no | no | puzzle sites, academic and Wikipedia-style refs, Steam and itch.io |
| takuzu-lab | takuzu | no | no | Wikipedia, App Store and Microsoft Store listings, GitHub and crates.io solvers, dCode sol |
| tangram-atelier | tangram puzzles for adults | no | no | Wikipedia, school and university resources, a retail product, UNSW news article |
| ten-pair-table | number match offline | no | no | App Store and Google Play listings, developer page |
| thermometer-studio | thermometer logic puzzles | no | no | App Store listings, puzzle sites, one academic paper |
| this-big | liars dice | no | no | Wikipedia, rules sites (gamerules, gameonfamily, officialgamerules), GitHub and itch.io pr |
| tripeaks-table | tripeaks offline | no | no | App Store and Google Play listings, desktop solitaire site, AlternativeTo |
| turncoat-shogi | shogi offline | no | no | App Store listings, F-Droid, Microsoft Store, itch.io, Wikipedia |
| twin-frames | dual board sliding puzzle | no | no | generic sliding-puzzle pages, patents; no matching product |
| unfollow | calm night market walk | no | no | Travel and event pages on night markets (Calgary, Chiang Mai, Taichung), Wanderlog, Street |
| vowel-garden | missing vowel word puzzles | no | no | Quiz sites (FunTrivia, Sporcle), printable worksheets, dCode solver |
| wake-the-cat | laser mirror puzzle | no | no | University physics demo pages, puzzle game pages, Unreal Engine forum, in-game guides |
| whimwood | wooden jigsaw puzzle | no | no | retail sites, Etsy, buying-guide articles |
| word-ladder-lane | word ladder puzzles | no | no | Wikipedia, cut-the-knot, puzzle and worksheet sites, Lulu and educational pages, GitHub so |
| word-search-shores | large print word search | no | no | Book retailers and publisher pages, large-print word search titles |
| word-square-studio | word square puzzles | no | no | Wikipedia, encyclopedia and academic pages, puzzle sites, Microsoft Store listing |
| yatzy-veranda | yatzy offline | no | no | App Store and BlueStacks listings, TapTap |
## What changed

- Returned a runlumi.app/games URL for 0 of 124 queries (0 of 6 baseline, 0 of 118 game queries). Baseline: 0 of 6.
- Cited in the AI answer for 0 of 124 queries. Baseline: 0 of 6.
- The brand queries behave as before: "Streamentry Puzzles games" finds nothing about the name, and "runlumi.app games" returns unrelated "Lumi" developers.
- `https://runlumi.app/games/sitemap.xml` answered HTTP 200 and has 236 `<loc>` entries (87 on 2026-12-19), so the site has grown but none of it was observed in these searches.
- Result sets for the game queries are mostly store listings or generic puzzle and game-guide pages, as in the baseline.

## Next

- Re-check about 2027-01-30 with the same six queries plus each game's `primary_query`.
- Google Search Console and Bing Webmaster Tools data, if the owner has set them up (domain property `runlumi.app`, sitemap submitted), is the real source for impressions, clicks and position. One search per query says only whether a page appeared in that search.
- Note for the next run: 118 distinct queries is well above the 26 the brief expected; decide whether to keep the full list.
