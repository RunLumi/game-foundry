extends RefCounted
## The rules (DESIGN.md › Rules): who has how many dice, what has been claimed, and what a doubt costs. All dice
## of a roll come from the game's seed and the number of the roll, before anybody says a word, so nothing that
## is said can change them. No nodes, no chance of its own.

const DICE := 5  # each begins with
const MAX_SEATS := 4

var seed_value := 0
var seats := 3
var wild := true  # ones count as every number
var spot := true  # "Exactly" is allowed
var roll := 0  # how many rolls before this one
var rolled: Array = []  # dice of each seat in this roll
var left: Array = []  # dice of each seat now: smaller than `rolled` once somebody has lost one
var turn := 0
var claims: Array = []  # [seat, count, face] of this roll, in order
var result: Dictionary = {}  # once the mugs are up: {"kind", "caller", "actual", "losers"}


static func start(seed_: int, seats_: int, first: int, wild_: bool, spot_: bool):
	var r = load("res://scripts/round.gd").new()
	r.seed_value = seed_
	r.seats = clampi(seats_, 2, MAX_SEATS)
	r.turn = posmod(first, r.seats)
	r.wild = wild_
	r.spot = spot_
	r.left.resize(r.seats)
	r.left.fill(DICE)
	r.rolled = r.left.duplicate()
	return r


## The dice of one seat in this roll, sorted.
func dice(seat: int) -> Array:
	return throw(seed_value, roll, rolled)[seat]


static func throw(seed_: int, roll_: int, counts: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/%d" % [seed_, roll_])
	var out: Array = []
	for n in counts:
		var d: Array = []
		for _k in int(n):
			d.append(rng.randi_range(1, 6))
		d.sort()
		out.append(d)
	return out


func total() -> int:
	return rolled.reduce(func(a: int, b: int) -> int: return a + b, 0)


func claim() -> Array:
	return [] if claims.is_empty() else [claims[-1][1], claims[-1][2]]


func is_open() -> bool:
	return not result.is_empty()


## Over when one is left, or the player at the phone is out: nobody has to watch the others finish.
func is_over() -> bool:
	return left[0] == 0 or left.count(0) == seats - 1


func has_won() -> bool:
	return is_over() and left[0] > 0


## More dice, or as many of a higher number. Wild ones are not claimed for themselves.
func may_claim(count: int, face: int) -> bool:
	if is_open() or count < 1 or count > total() or face < (2 if wild else 1) or face > 6:
		return false
	var c := claim()
	return c.is_empty() or count > c[0] or (count == c[0] and face > c[1])


## The smallest count that may be claimed for a number; 0 when none is left.
func least(face: int) -> int:
	var c := claim()
	var n: int = 1 if c.is_empty() else c[0] if face > c[1] else c[0] + 1
	return n if may_claim(n, face) else 0


func can_raise() -> bool:
	return range(1, 7).any(func(f: int) -> bool: return least(f) > 0)


func say(count: int, face: int) -> bool:
	if not may_claim(count, face):
		return false
	claims.append([turn, count, face])
	turn = after(turn)
	return true


## The next seat that still has dice.
func after(seat: int) -> int:
	for k in range(1, seats + 1):
		if left[(seat + k) % seats] > 0:
			return (seat + k) % seats
	return seat


static func counts(d: int, face: int, wild_: bool) -> bool:
	return d == face or (wild_ and d == 1)


## How many dice on the whole table count for a number.
func actual(face: int) -> int:
	var n := 0
	for d in throw(seed_value, roll, rolled):
		for v in d:
			n += 1 if counts(v, face, wild) else 0
	return n


## The mugs go up. "doubt": the claimer loses a die when there are fewer, else whoever doubted.
## "spot": everybody else loses one when it is exact, else whoever said so.
func call_it(kind: String) -> bool:
	if claims.is_empty() or is_open() or not kind in ["doubt", "spot"] or (kind == "spot" and not spot):
		return false
	result = _settle(kind, turn)
	for s in result["losers"]:
		left[s] -= 1
	return true


func _settle(kind: String, caller: int) -> Dictionary:
	var c := claim()
	var n := actual(c[1])
	var losers: Array = [caller]
	if kind == "doubt" and n < c[0]:
		losers = [int(claims[-1][0])]
	elif kind == "spot" and n == c[0]:
		losers = range(seats).filter(func(s: int) -> bool: return s != caller and rolled[s] > 0)
	return {"kind": kind, "caller": caller, "actual": n, "losers": losers}


## A new roll. Whoever lost a die begins, or the next one with dice; after an exact call the caller.
func next_roll() -> bool:
	if not is_open() or is_over():
		return false
	var exact: bool = result["kind"] == "spot" and result["actual"] == claim()[0]
	var first: int = result["caller"] if exact else result["losers"][0]
	turn = first if left[first] > 0 else after(first)
	roll += 1
	rolled = left.duplicate()
	claims = []
	result = {}
	return true


func to_dict() -> Dictionary:
	return {"seed": str(seed_value), "seats": seats, "wild": wild, "spot": spot, "roll": roll, "rolled": rolled.duplicate(),
		"first": claims[0][0] if not claims.is_empty() else turn, "claims": claims.map(func(c: Array) -> Array: return [c[1], c[2]]),
		"kind": result.get("kind", "")}


static func _whole(v: Variant, lo: int, hi: int) -> int:
	if not (v is int or v is float) or is_nan(float(v)) or float(v) != floorf(float(v)) or float(v) < lo or float(v) > hi:
		return -1
	return int(v)


## null when anything does not fit. The claims are made again one by one, so a round that breaks a rule is not loaded.
static func from_dict(d: Variant):
	if not d is Dictionary or not d.get("seed") is String or not (d["seed"] as String).is_valid_int():
		return null
	var n := _whole(d.get("seats"), 2, MAX_SEATS)
	var first := _whole(d.get("first"), 0, n - 1)
	var roll_ := _whole(d.get("roll"), 0, MAX_SEATS * DICE)
	if n < 0 or first < 0 or roll_ < 0 or not d.get("wild") is bool or not d.get("spot") is bool or not d.get("rolled") is Array or d["rolled"].size() != n:
		return null
	var r = start((d["seed"] as String).to_int(), n, first, d["wild"], d["spot"])
	r.roll = roll_
	r.rolled = []
	for v in d["rolled"]:
		r.rolled.append(_whole(v, 0, DICE))
	r.left = r.rolled.duplicate()
	if -1 in r.rolled or r.rolled[first] == 0 or r.is_over() or not d.get("claims") is Array:
		return null
	for c in d["claims"]:
		if not c is Array or c.size() != 2 or not r.say(_whole(c[0], 1, 20), _whole(c[1], 1, 6)):
			return null
	if not d.get("kind") is String or (d["kind"] != "" and not r.call_it(d["kind"])):
		return null
	return r
