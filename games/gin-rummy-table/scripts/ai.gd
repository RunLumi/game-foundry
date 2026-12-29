extends RefCounted
## The computer opponent at three levels, and the hints. Every level sees the same things a
## person across the table sees: its own cards, the discard pile, and which cards you took from
## that pile. It never reads your hand or the order of the stock (tests/test_fair.gd changes
## both and gets the same moves).
##   GENTLE  throws its highest loose card, leaves runs in the pile, and does not knock early.
##   STEADY  keeps pairs and neighbours that can still become groups.
##   SHARP   also remembers what you took, avoids feeding it, and knocks when it pays.
## How far apart they are is measured in tests/test_levels.gd.

const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")

enum { GENTLE, STEADY, SHARP }
const LEVELS := 3
## Gentle does not knock while more cards than this are in the stock (about six turns each).
const GENTLE_WAIT := 19
## What one card that would complete a group is worth, in deadwood points.
## It fades as the stock runs down.
const OUT_WORTH := [0.0, 2.0, 1.5]
## What feeding the other side costs, in deadwood points (SHARP only).
const DANGER_WORTH := 0.5


## "discard" to take the upcard, else "stock".
static func draw_choice(st: Dictionary, level: int = STEADY) -> String:
	var hand: Array = st["hands"][st["turn"]]
	var top: int = (st["discard"] as Array).back()
	if R.joins_group(hand, top):
		return "stock" if level == GENTLE and _in_run(hand, top) else "discard"
	if level == SHARP and R.deadwood(hand) > R.KNOCK_MAX:
		var grown := hand + [top]
		if int(R.best_discard(grown, top)["dw"]) <= knock_limit(level, (st["stock"] as Array).size()):
			return "discard"  # a low card that lets it knock at once
	return "stock"


## True when `top` would join `hand` as part of a run. GENTLE does not see those in the pile.
static func _in_run(hand: Array, top: int) -> bool:
	for m in R.best(hand + [top])["melds"]:
		if top in m["cards"]:
			return m["kind"] == "run"
	return false


## Highest deadwood the level knocks with, by what is left in the stock.
static func knock_limit(level: int, stock_left: int) -> int:
	match level:
		GENTLE:
			return 0 if stock_left > GENTLE_WAIT else R.KNOCK_MAX
		SHARP:
			return R.KNOCK_MAX if stock_left > 24 else (6 if stock_left > 18 else 4)
	# Early on wait for a lean hand; late in the stock take what there is.
	return 4 if stock_left > 20 else (7 if stock_left > 12 else R.KNOCK_MAX)


## What to do with the 11 cards held: {card, knock}.
static func discard_choice(st: Dictionary, level: int = STEADY) -> Dictionary:
	var who: int = st["turn"]
	var low := R.best_discard(st["hands"][who], st["taken"])
	if int(low["dw"]) <= knock_limit(level, (st["stock"] as Array).size()) and R.can_knock(st, who, low["card"]):
		return {"card": low["card"], "knock": true}
	return {"card": low["card"] if level == GENTLE else keep_choice(st, who, level), "knock": false}


## The discard that leaves the hand with the best prospects: little deadwood, and loose cards
## that can still join a group.
static func keep_choice(st: Dictionary, who: int, level: int) -> int:
	var hand: Array = st["hands"][who]
	var gone := {}  # cards that cannot come: in the pile, or in the other hand as far as seen
	for c in st["discard"]:
		gone[c] = true
	var hope: float = OUT_WORTH[level] * clampf(((st["stock"] as Array).size() - 6.0) / 25.0, 0.0, 1.0)
	var took: Array = R.took_by(st, 1 - who) if level == SHARP else []
	for c in took:
		gone[c] = true
	var pick := -1
	var low := INF
	for c in hand:
		if c == st["taken"]:
			continue
		var rest := hand.duplicate()
		rest.erase(c)
		var b := R.best(rest)
		var score: float = float(b["points"]) - hope * outs(b, gone) - 0.01 * R.points(c)
		if level == SHARP:
			score += DANGER_WORTH * danger(c, took, gone, hand)
		if score < low:
			low = score
			pick = c
	return pick


## How many points of loose cards can still be saved, counted once for every unseen card that
## would complete a group.
static func outs(b: Dictionary, gone: Dictionary) -> float:
	var dead: Array = b["dead"]
	var total := 0.0
	for i in dead.size():
		for j in range(i + 1, dead.size()):
			var a: int = dead[i]
			var c: int = dead[j]
			var n := 0
			if R.rank(a) == R.rank(c):
				for s in 4:
					var x: int = s * 13 + R.rank(a)
					if x != a and x != c and not gone.has(x) and not x in dead:
						n += 1
			elif R.suit(a) == R.suit(c) and absi(R.rank(a) - R.rank(c)) <= 2:
				var lo := mini(a, c)
				var hi := maxi(a, c)
				if hi - lo == 2:
					n = 0 if gone.has(lo + 1) else 1
				else:
					if R.rank(lo) > 0 and not gone.has(lo - 1):
						n += 1
					if R.rank(hi) < 12 and not gone.has(hi + 1):
						n += 1
			total += n * (R.points(a) + R.points(c)) * 0.1
	return total


## How likely `c` is to help the other side: it fits what they took, or its neighbours are unseen.
static func danger(c: int, took: Array, gone: Dictionary, hand: Array) -> float:
	var d := 0.0
	for t in took:
		var apart := absi(R.rank(t) - R.rank(c))
		if apart == 0:
			d += 5.0
		elif R.suit(t) == R.suit(c) and apart <= 2:
			d += 5.0 if apart == 1 else 2.5
	var free := 0
	for s in 4:
		var x: int = s * 13 + R.rank(c)
		if x != c and not gone.has(x) and not x in hand:
			free += 1
	for step in [-1, 1]:
		if R.rank(c) + step >= 0 and R.rank(c) + step <= 12 and not gone.has(c + step) and not (c + step) in hand:
			free += 1
	return d + free * 0.4


## The best discard for a hand of 11, and why, in one plain sentence (used for hints).
static func discard_hint(st: Dictionary, who: int) -> Dictionary:
	var pick := R.best_discard(st["hands"][who], st["taken"])
	var card: int = pick["card"]
	var dw: int = pick["dw"]
	var why := I18n.t("Discard this: %s. You keep %d deadwood, the lowest you can reach.") % [R.name_of(card), dw]
	if dw == 0:
		why = I18n.t("Discard this for gin: %s. Every card you keep is in a group.") % R.name_of(card)
	elif dw <= R.KNOCK_MAX:
		why = I18n.t("Discard this to knock: %s. You keep %d deadwood, at most 10.") % [R.name_of(card), dw]
	return {"card": card, "dw": dw, "why": why}


## Which pile to draw from, and why.
static func draw_hint(st: Dictionary, who: int) -> Dictionary:
	var hand: Array = st["hands"][who]
	var top: int = (st["discard"] as Array).back()
	if R.joins_group(hand, top):
		return {"from": "discard", "why": I18n.t("Take this card: %s. It joins a group in your hand.") % R.name_of(top)}
	return {"from": "stock", "why": I18n.t("This card joins no group: %s. Draw from the stock.") % R.name_of(top)}
