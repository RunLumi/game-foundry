extends RefCounted
## Golf Solitaire rules, pure and testable, with the same functions and the same state shape as
## rules.gd (TriPeaks), so the table, the undo history and the hints work for both games:
##   tab   35 ints: seven columns of five, position = row * 7 + column, row 4 in front;
##         a card id, or -1 once cleared
##   stock, waste, run and moves as in rules.gd
## Every card lies face up. Only the front card of a column can be played, one rank above or below
## the pile card. The Ace and the King are not neighbours here.

const Tri = preload("res://scripts/rules.gd")

const TAB := 35
const COLS := 7
const ROWS := 5
const STOCK_START := 16  # 35 + 16 + 1 pile card = 52
const RANKS := Tri.RANKS
const SUITS := Tri.SUITS
const RANK_WORD := Tri.RANK_WORD


static func suit(c: int) -> int:
	return c / 13


static func rank(c: int) -> int:
	return c % 13


## The layout shuffled from a seed (golf_deals.gd turns deal numbers into seeds).
static func layout(shuffle_seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = shuffle_seed * 2654435761 + 777001  # not the shuffles of the TriPeaks deals
	var deck: Array = range(52)
	for i in range(51, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = deck[i]
		deck[i] = deck[j]
		deck[j] = t
	return {"tab": deck.slice(0, TAB), "stock": deck.slice(TAB + 1), "waste": [deck[TAB]], "run": 0}


static func copy(st: Dictionary) -> Dictionary:
	return Tri.copy(st)


static func cleared(st: Dictionary) -> int:
	return (st["tab"] as Array).count(-1)


static func won(st: Dictionary) -> bool:
	return cleared(st) == TAB


static func top(st: Dictionary) -> int:
	return Tri.top(st)


static func adjacent(a: int, b: int) -> bool:
	return a >= 0 and b >= 0 and absi(rank(a) - rank(b)) == 1


## The ranks that fit on the pile card, lowest first: two of them, or one for an Ace or a King.
static func fitting_ranks(st: Dictionary) -> Array:
	var r := rank(top(st))
	return [r - 1, r + 1].filter(func(x: int) -> bool: return x >= 0 and x <= 12)


static func exposed(st: Dictionary, i: int) -> bool:
	var tab: Array = st["tab"]
	return tab[i] != -1 and (i + COLS >= TAB or tab[i + COLS] == -1)


static func can_play(st: Dictionary, i: int) -> bool:
	return exposed(st, i) and adjacent(st["tab"][i], top(st))


## 1 when clearing position i frees the card behind it, 0 when its column is then empty.
static func uncovers(_st: Dictionary, i: int) -> int:
	return 1 if i >= COLS else 0


static func can_draw(st: Dictionary) -> bool:
	return Tri.can_draw(st)


static func apply(st: Dictionary, m: Dictionary) -> Dictionary:
	return Tri.apply(st, m)


static func legal_moves(st: Dictionary) -> Array:
	var out: Array = []
	for i in TAB:
		if can_play(st, i):
			out.append({"t": "play", "i": i})
	if can_draw(st):
		out.append({"t": "draw"})
	return out


static func can_move(st: Dictionary, m: Dictionary) -> bool:
	if m.get("t") == "draw":
		return can_draw(st)
	return m.get("t") == "play" and m.get("i") is int and m["i"] >= 0 and m["i"] < TAB and can_play(st, m["i"])


## Nothing left to do: the stock is empty and no front card fits the pile card.
static func stuck(st: Dictionary) -> bool:
	if won(st) or can_draw(st):
		return false
	for i in TAB:
		if can_play(st, i):
			return false
	return true


static func key(st: Dictionary) -> String:
	return Tri.key(st)


## The playable card with the most follow-up plays, then the one in the longest column; -1 if none.
static func best_play(st: Dictionary) -> int:
	var best := -1
	var best_score := -1
	for i in TAB:
		if not can_play(st, i):
			continue
		var nx := apply(st, {"t": "play", "i": i})
		var score := i / COLS
		for j in TAB:
			if can_play(nx, j):
				score += 10
		if score > best_score:
			best_score = score
			best = i
	return best


## Plays best_play, else the stock, until the table is cleared or stuck.
static func autoplay(st: Dictionary) -> Array:
	var moves: Array = []
	var cur := copy(st)
	while not won(cur) and not stuck(cur):
		var i := best_play(cur)
		var m: Dictionary = {"t": "play", "i": i} if i >= 0 else {"t": "draw"}
		moves.append(m)
		cur = apply(cur, m)
	return moves


## True if st can be a position of the deal `start`, and no column has a hole in it.
static func same_deal(start: Dictionary, st: Dictionary) -> bool:
	var tab: Array = st["tab"]
	for i in TAB:
		if tab[i] == -1:
			if i + COLS < TAB and tab[i + COLS] != -1:
				return false
		elif tab[i] != start["tab"][i]:
			return false
	var stock: Array = st["stock"]
	return stock.size() <= STOCK_START and stock == (start["stock"] as Array).slice(0, stock.size())


static func valid(st: Variant) -> bool:
	return Tri.valid_for(st, TAB)


static func normalised(st: Dictionary) -> Dictionary:
	return Tri.normalised(st)
