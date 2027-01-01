# Translating Rooftop Two

Big Two (Big 2, Deuces, Pusoy Dos, 鋤大D, 大老二, Capsa Banting), a climbing card game for one person against three computer players on a tenement roof. Players are adults of 40 and older. Tone: a dry, friendly neighbour. Short, natural sentences. Informal "you" where games for adults use it. Never "wrong", never "hurry", no exclamation marks.

## In the game: `i18n/ui/<locale>.json`
A JSON object with exactly the keys of `i18n/ui/en.json` (the key is the English text) and the translation as value.
- Keep every `%s` and `%d`, the same number in the same order. `%s` is mostly a name: Mei, Bo, Rosa, or the word for "You" is never put there except in "%s is out first"-like lists. `%s's cards`, `Beat %s's pair`: choose a form that works with any undeclined name.
- **Very short, or it does not fit:** "You" (a shop sign: at most about 6 letters), "Pass" (at most about 7 letters), "Play" (button), "Menu", "Count up" (button: add the points), "Next hand", "Single", "Easy"/"Steady"/"Sharp".
- Sentences of the play screen ("Beat ...", "Only ...", "You hold ...", "Nothing you hold ...", hints) have two lines of about 38 letters. Stay at most about as long as the English.
- Numbers such as "%d of %d: %s." become for example "2 von 17: Paar."
- "storey" is a floor of the house; "house rules" are the rules agreed at home; "deal" is the distribution of the cards; "hand" in "Next hand" is a round of play from the deal until somebody is out; "round" ends when everybody passes; "match" is several hands.
- Suits and ranks: the usual words of card players. Poker names of the five-card plays (straight, flush, full house, four of a kind, straight flush): what card players of the language really say.
- Local names of the game where the language has one (Chinese 鋤大D / 大老二, Indonesian Capsa Banting). Do not translate "Rooftop Two", Mei, Bo, Rosa.

## In the stores: `docs/store/i18n/<code>.json`
The same fields as `docs/store/i18n/en.json`: `lang` (the file name), `status` exactly "machine draft; native review pending", `subtitle` (at most 30 characters), `keywords` (at most 100 bytes in UTF-8, comma separated without spaces after commas, no word of the title "Big 2 Offline: Rooftop Two" and none of the subtitle again; local names of the game first), `short_description` (at most 80 characters), `promotional_text` (at most 170), `description` (at most 4000, all paragraphs, nothing added, nothing left out). No claims beyond the English. No emoji, no prices, no "best" or "number one".

## Check
`python3 tools/i18n_build.py --check <locale> ...` must say 0 problems.
