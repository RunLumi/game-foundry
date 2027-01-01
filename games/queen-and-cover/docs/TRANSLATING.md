# Translating Queen & Cover

Carrom (karrom, caram), the board game from South Asia in which a heavy disc, the striker, is flicked at small round pieces to send them into four corner pockets. For one person against three regulars of an old corner cafe (Nilu, Homi, Tara), for two people on one phone, or alone. Players are adults of 40 and older. Tone: a dry, friendly regular at the next table. Short, natural sentences. Informal "you" where games for adults use it. Never "wrong", never "hurry", no exclamation marks.

## In the game: `i18n/ui/<locale>.json`
A JSON object with exactly the keys of `i18n/ui/en.json` (the key is the English text) and the translation as value.
- Keep every `%s` and `%d`, the same number in the same order. `%s` in "%s plays." and the like is a name (Nilu, Homi, Tara) or the word for "Player 1" / "Player 2": choose a form that works with any undeclined name of any gender.
- **Very short, or it does not fit:** "You" (a name plate: at most about 7 letters), "Player 1"/"Player 2" (at most about 10), "Shoot" (the main button: at most about 10 letters, a command: play the stroke), "Result" (button), "Menu" (at most about 7), "Strokes: %d".
- Sentences of the play screen ("Your turn. ...", "%s ...", hints, "The queen ...") have two lines of about 38 letters. Stay at most about as long as the English.
- **Words of the game.** "piece": the small round discs; use what carrom players of your language say, or "piece"/"disc". "striker": the heavy disc one flicks; the word players use (often a loan word). "stroke": one flick of the striker, one turn of play; use ONE word for it everywhere. "board": both the wooden board and one round of play; if your language needs two words, use the word for a round in "One board", "Next board", "You win this board." "pocket" (verb): to send a piece into a corner pocket. "the queen": the red piece; "she" only if natural. "cover": to pocket one of your own pieces right after the queen so that you may keep her; the usual term if there is one. "powder": the fine white powder on the board; "line in the powder": the track a piece left. "side": one of the two players. "Record": wins and losses so far, NOT a music record. "Key": the legend that explains the marks. "None": no aiming line. "Long"/"Short": the aiming line.
- "cream" and "black" are the colors of the pieces; "white" is fine where players say so.
- "easygoing", "steady", "sharp" describe how well somebody plays.
- "Nobody can finish" means nobody can win the round.
- Do not translate "Queen & Cover", Nilu, Homi, Tara.

## In the stores: `docs/store/i18n/<code>.json`
The same fields as `docs/store/i18n/en.json`: `lang` (the file name), `status` exactly "machine draft; native review pending", `subtitle` (at most 30 characters), `keywords` (at most 100 BYTES in UTF-8, comma separated without spaces after commas, no word of the title "Carrom Offline: Queen & Cover" and none of the subtitle again; local names and spellings of the game first), `short_description` (at most 80 characters), `promotional_text` (at most 170), `description` (at most 4000, all paragraphs, nothing added, nothing left out). No claims beyond the English. No emoji, no prices, no "best" or "number one", no names of other apps.

## Check
`python3 tools/i18n_build.py --check <locale> ...` must say 0 problems.
