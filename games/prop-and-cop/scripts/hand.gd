extends RefCounted
## One deal of solo whist: the auction, the tricks and the score. Knows nothing of screens or of who is a person.
## Seats are 0 to 3, clockwise. A card is suit * 13 + rank; rank 0 is the two, rank 12 the ace.

const PASS := 0
const PROP := 1
const COP := 2
const SOLO := 3
const MISERE := 4
const ABUNDANCE := 5
const ROYAL := 6  # abundance in the turned-up suit: only said over somebody's abundance
const OPEN := 7
const DECLARED := 8
## Tricks needed (none allowed for the two misères) and what each of the others pays or gets.
const NEEDS := [0, 8, 8, 5, 0, 9, 9, 0, 13]
const WORTH := [0, 1, 1, 1, 2, 3, 3, 4, 6]
const NOBODY := -1
const NO_TRUMPS := -1

var seed_value := 0
var dealer := 3
var dealt: Array = []  # the four hands as dealt, each sorted
var turned := 0  # the last card, the dealer's, shown to everybody
var bids: Array = []  # [seat, bid] in order
var phase := "bid"  # bid, suit (an abundance names its trumps), play, over
var turn := 0
var contract := PASS
var declarer := NOBODY
var partner := NOBODY  # who said cop
var trumps := NO_TRUMPS
var plays: Array = []  # [seat, card] in order, all tricks
var stops := true  # a hand ends as soon as it is decided


static func deal(seed_: int, dealer_: int, stops_: bool = true):
	var h = new()
	h.seed_value = seed_
	h.dealer = posmod(dealer_, 4)
	h.stops = stops_
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var pack: Array = range(52)
	for i in range(51, 0, -1):  # Fisher-Yates: every order is as likely as any other
		var j := rng.randi_range(0, i)
		var c: int = pack[i]
		pack[i] = pack[j]
		pack[j] = c
	h.dealt = [[], [], [], []]
	for i in 52:  # threes, and the last four one by one, to the left of the dealer first
		h.dealt[(h.dealer + 1 + (i / 3 if i < 48 else i)) % 4].append(pack[i])
	h.turned = pack[51]
	for s in 4:
		h.dealt[s].sort()
	h.turn = h.eldest()
	return h


## The player to the left of the dealer speaks first and leads.
func eldest() -> int:
	return (dealer + 1) % 4


static func suit(card: int) -> int:
	return card / 13


static func rank(card: int) -> int:
	return card % 13


# ── the auction ─────────────────────────────────────────────────────────────
func top() -> Array:
	for i in range(bids.size() - 1, -1, -1):
		if bids[i][1] != PASS:
			return bids[i]
	return [NOBODY, PASS]


func has_passed(seat: int) -> bool:
	return bids.any(func(b: Array) -> bool: return b[0] == seat and b[1] == PASS)


## The player to the left of the dealer may still accept a proposal after having passed, once.
func _may_return(seat: int) -> bool:
	return seat == eldest() and bids.size() >= 4 and bids[0] == [seat, PASS] \
		and bids.filter(func(b: Array) -> bool: return b[0] == seat).size() == 1 \
		and bids.filter(func(b: Array) -> bool: return b[1] != PASS).size() == 1 and top()[1] == PROP


## A proposal that nobody took may still become something higher.
func is_left_alone() -> bool:
	return phase == "bid" and top() == [turn, PROP]


func options(seat: int) -> Array:
	if phase != "bid" or seat != turn:
		return []
	var high: int = top()[1]
	if has_passed(seat):
		return [PASS, COP]
	var out: Array = [PASS]
	for b in range(PROP, DECLARED + 1):
		if b > high and (b != COP or high == PROP and top()[0] != seat) and (b != ROYAL or high == ABUNDANCE):
			out.append(b)
	return out


func say(bid: int) -> bool:
	if not bid in options(turn):
		return false
	var alone := is_left_alone()
	bids.append([turn, bid])
	if alone and bid == PASS:
		_end_auction(true)
	else:
		_next_bidder()
	return true


func _next_bidder() -> void:
	var high := top()
	var with := _proposer() if high[1] == COP else NOBODY
	for k in range(1, 5):
		var s := (turn + k) % 4
		if s == high[0] or s == with:
			continue
		if not has_passed(s) or _may_return(s):
			turn = s
			return
	if high[1] == PROP:
		turn = high[0]  # left alone with the proposal
		return
	_end_auction(high[1] == PASS)


func _proposer() -> int:
	for b in bids:
		if b[1] == PROP:
			return b[0]
	return NOBODY


func _end_auction(thrown: bool) -> void:
	if thrown:
		phase = "over"
		turn = NOBODY
		return
	contract = top()[1]
	declarer = top()[0]
	if contract == COP:
		partner = declarer
		declarer = _proposer()
	trumps = suit(turned) if contract in [PROP, COP, SOLO, ROYAL] else NO_TRUMPS
	phase = "suit" if contract == ABUNDANCE else "play"
	turn = declarer if contract in [ABUNDANCE, DECLARED] else eldest()


func name_trumps(s: int) -> bool:
	if phase != "suit" or s < 0 or s > 3:
		return false
	trumps = s
	phase = "play"
	turn = eldest()
	return true


func is_thrown_in() -> bool:
	return phase == "over" and contract == PASS


# ── play ────────────────────────────────────────────────────────────────────
func hand(seat: int) -> Array:
	var out: Array = dealt[seat].duplicate()
	for p in plays:
		if p[0] == seat:
			out.erase(p[1])
	return out


## The cards of the trick that is being played; empty when the next one has not begun.
func trick() -> Array:
	return plays.slice(plays.size() - plays.size() % 4)


func last_trick() -> Array:
	var whole := plays.size() - plays.size() % 4
	return plays.slice(whole - 4, whole) if whole > 0 else []


func legal(seat: int) -> Array:
	if phase != "play" or seat != turn:
		return []
	var mine := hand(seat)
	var on := trick()
	if on.is_empty():
		return mine
	var follow := mine.filter(func(c: int) -> bool: return suit(c) == suit(on[0][1]))
	return mine if follow.is_empty() else follow


static func beats(card: int, best: int, trumps_: int) -> bool:
	return card > best if suit(card) == suit(best) else suit(card) == trumps_


static func winner_of(cards: Array, trumps_: int) -> Array:
	var best: Array = cards[0]
	for p in cards:
		if beats(p[1], best[1], trumps_):
			best = p
	return best


func play(card: int) -> bool:
	if not card in legal(turn):
		return false
	plays.append([turn, card])
	turn = (turn + 1) % 4 if plays.size() % 4 != 0 else winner_of(last_trick(), trumps)[0]
	settle()
	return true


## Ends the hand when it is played out, or decided and not to be played on. True when it ended now.
func settle() -> bool:
	if phase != "play" or plays.size() % 4 != 0 or plays.size() < 52 and not (stops and decided() != 0):
		return false
	phase = "over"
	turn = NOBODY
	return true


## How many tricks each seat has won.
func tricks() -> Array:
	var out := [0, 0, 0, 0]
	for i in range(0, plays.size() - 3, 4):
		out[winner_of(plays.slice(i, i + 4), trumps)[0]] += 1
	return out


func is_misere() -> bool:
	return contract in [MISERE, OPEN]


## Tricks of the side that bid.
func made() -> int:
	return 0 if declarer == NOBODY else tricks()[declarer] + (tricks()[partner] if partner != NOBODY else 0)


func same_side(a: int, b: int) -> bool:
	return (a == declarer or a == partner) == (b == declarer or b == partner)


## 1 when the contract can no longer fail, -1 when it can no longer be made, 0 while it is open.
func decided() -> int:
	if declarer == NOBODY or phase in ["bid", "suit"]:
		return 0
	var played := plays.size() / 4
	if is_misere():
		return -1 if made() > 0 else 1 if played == 13 else 0
	if made() >= NEEDS[contract]:
		return 1
	return -1 if made() + 13 - played < NEEDS[contract] else 0


## What each seat wins or loses. The four always add up to nothing.
func score() -> Array:
	var out := [0, 0, 0, 0]
	if phase != "over" or contract == PASS:
		return out
	var w: int = WORTH[contract] * decided()
	for s in 4:
		if partner != NOBODY:
			out[s] = w if same_side(s, declarer) else -w
		else:
			out[s] = 3 * w if s == declarer else -w
	return out


## The open misère: that hand lies on the table once the first trick is over.
func is_shown(seat: int) -> bool:
	return contract == OPEN and seat == declarer and plays.size() >= 4


# ── saving ──────────────────────────────────────────────────────────────────
## The seed and everything that was said and played are enough to make the hand again.
func to_dict() -> Dictionary:
	return {"seed": str(seed_value), "dealer": dealer, "stops": stops, "bids": bids.map(func(b: Array) -> int: return b[1]),
		"trumps": trumps if contract == ABUNDANCE else NO_TRUMPS, "cards": plays.map(func(p: Array) -> int: return p[1])}


## null when anything in it could not have happened at a table.
static func from_dict(d: Variant):
	if not d is Dictionary or not d.get("seed") is String or not str(d["seed"]).is_valid_int() or not d.get("bids") is Array or not d.get("cards") is Array:
		return null
	if not _whole(d.get("dealer"), 0, 3) or not _whole(d.get("trumps"), -1, 3) or d["bids"].size() > 40 or d["cards"].size() > 52:
		return null
	var h = deal(str(d["seed"]).to_int(), int(d["dealer"]), false)
	for b in d["bids"]:
		if not _whole(b, 0, DECLARED) or not h.say(int(b)):
			return null
	if h.phase == "suit" and int(d["trumps"]) >= 0:
		h.name_trumps(int(d["trumps"]))
	for c in d["cards"]:
		if not _whole(c, 0, 51) or not h.play(int(c)):
			return null
	# The setting may have been changed during the hand, so it counts only now.
	h.stops = not (d.get("stops") is bool and d["stops"] == false)
	h.settle()
	return h


static func _whole(v: Variant, lo: int, hi: int) -> bool:
	return (v is int or v is float) and float(v) == floorf(float(v)) and float(v) >= lo and float(v) <= hi


## The same hand as it was before the last move of `seat`; null when that seat has not moved.
func before_last_of(seat: int):
	var d := to_dict()
	for i in range(plays.size() - 1, -1, -1):
		if plays[i][0] == seat:
			d["cards"] = d["cards"].slice(0, i)
			return from_dict(d)
	d["cards"] = []
	d["trumps"] = NO_TRUMPS
	if contract == ABUNDANCE and declarer == seat and phase != "suit":
		return from_dict(d)
	for i in range(bids.size() - 1, -1, -1):
		if bids[i][0] == seat:
			d["bids"] = d["bids"].slice(0, i)
			return from_dict(d)
	return null
