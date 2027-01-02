extends RefCounted
## What a turn is worth under the house rules, worked out exactly: every roll, every choice, back from
## the largest turn to the smallest. `worth(n, p)` is the average a perfect player ends the turn with
## when about to roll n dice with p points set aside.
## Three farkles in a row (an optional rule) are left out: the loss hangs on earlier turns.

const R = preload("res://scripts/rules.gd")
const CAP := 8000  # above this a turn is treated as banked or lost
const MOST := "most"    # as many points as possible
const REACH := "reach"  # get to `need` or lose: the last turn of a match

var house: Dictionary
var need := 0
var room := R.MAX_SCORE
var aim := MOST
var cap := CAP  # the largest turn worked out; past the goal there is nothing left to work out
var _rolls: Array = []   # [n] -> see rolls_of()
var _worth: Array = []   # [n] -> PackedFloat64Array by points / STEP

var _scores: Dictionary = {}  # points by count code (sum of POW7)
var _asked: Array = []
var _answer: Array = []

const POW7 := [0, 1, 7, 49, 343, 2401, 16807]
static var _roll_cache: Dictionary = {}   # rules -> [rolls, scores]


## `need_points`: fewer cannot be banked. `room_points`: more than this brings nothing (the goal).
func _init(rules: Dictionary, need_points: int = 0, room_points: int = R.MAX_SCORE, aim_for: String = MOST) -> void:
	house = rules
	need = need_points
	room = room_points
	aim = aim_for
	cap = mini(CAP, need if aim == REACH else maxi(need, room))
	cap += (R.STEP - cap % R.STEP) % R.STEP
	_rolls = rolls_of(house)
	_scores = _roll_cache[_key(house)][1]
	_solve()


## What banking p points is worth.
func bank(p: int) -> float:
	if p < need:
		return 0.0
	return 1.0 if aim == REACH else float(mini(p, room))


func worth(n: int, p: int) -> float:
	if p > cap:
		return bank(p) * (1.0 - R.bust_probability(n, house))
	return _worth[n][p / R.STEP]


## After setting dice aside with p points in the turn and `rest` dice to roll: the better of the two.
func after(rest: int, p: int) -> float:
	return maxf(bank(p), worth(rest, p))


## Every choice in a roll, best first: [{"mask", "points", "rest", "total", "bank", "roll", "value"}].
## Choices that give the same points with the same number of dice appear once. Do not change the result.
func choices(dice: Array, p: int) -> Array:
	var asked := [dice.duplicate(), p]
	if asked == _asked:
		return _answer
	var out: Array = []
	var seen := {}
	var codes := PackedInt64Array([0])
	var sizes := PackedInt32Array([0])
	for mask in range(1, 1 << dice.size()):
		var low := mask & -mask
		var place := 0
		while (1 << place) != low:
			place += 1
		codes.append(codes[mask ^ low] + POW7[dice[place]])
		sizes.append(sizes[mask ^ low] + 1)
		var points: int = _scores.get(codes[mask], 0)
		if points == 0:
			continue
		var rest := R.remaining(dice.size(), sizes[mask])
		var key := rest * 100000 + points
		if seen.has(key):
			continue
		seen[key] = true
		var total := p + points
		out.append({"mask": mask, "points": points, "rest": rest, "total": total,
			"bank": bank(total), "roll": worth(rest, total), "value": after(rest, total)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["value"] > b["value"] if not is_equal_approx(a["value"], b["value"]) else a["points"] > b["points"])
	_asked = asked
	_answer = out
	return out


## Written out flat (no calls, packed arrays): it runs on old phones in the middle of a match.
func _solve() -> void:
	var size := cap / R.STEP + 1
	var banked := PackedFloat64Array()
	banked.resize(size + 200)  # the largest single choice is far below 200 steps
	for k in banked.size():
		banked[k] = bank(k * R.STEP)
	# after_[n][k]: the better of banking and rolling n dice with k steps of points.
	var after_: Array = [PackedFloat64Array()]
	_worth = [PackedFloat64Array()]
	for n in range(1, 7):
		var row := banked.duplicate()
		var miss := 1.0 - R.bust_probability(n, house)
		for k in range(size, row.size()):
			row[k] = maxf(banked[k], banked[k] * miss)
		after_.append(row)
		var w := PackedFloat64Array()
		w.resize(size)
		_worth.append(w)
	for k in range(size - 1, -1, -1):
		var next := PackedFloat64Array([0, 0, 0, 0, 0, 0, 0])
		for n in range(1, 7):
			var flat: PackedFloat64Array = _rolls[n]
			var sum := 0.0
			var i := 0
			while i < flat.size():
				var chance := flat[i]
				var stop := i + 2 + int(flat[i + 1]) * 2
				i += 2
				var top := 0.0
				while i < stop:
					var v: float = after_[int(flat[i])][k + int(flat[i + 1])]
					if v > top:
						top = v
					i += 2
				sum += chance * top
			next[n] = sum
		for n in range(1, 7):
			_worth[n][k] = next[n]
			after_[n][k] = maxf(banked[k], next[n])


## For each number of dice: the different sets of choices a roll can offer and how likely each is, as one
## flat list: chance, number of choices, then dice left and points / STEP for each choice.
static func rolls_of(rules: Dictionary) -> Array:
	var key := _key(rules)
	if _roll_cache.has(key):
		return _roll_cache[key][0]
	var scored := {}
	for n in range(1, 7):
		_each_roll(n, 1, [], func(dice: Array) -> void:
			var code := 0
			for d in dice:
				code += POW7[d]
			scored[code] = R.score(dice, rules))
	var out: Array = [[]]
	for n in range(1, 7):
		var groups := {}
		var factorial := 1
		for i in range(2, n + 1):
			factorial *= i
		_each_roll(n, 1, [], func(dice: Array) -> void:
			# The best points for each number of dice kept, over every part of this roll.
			var parts := {0: 0}  # count code -> dice used
			for d in dice:
				for code in parts.keys():
					parts[code + POW7[d]] = parts[code] + 1
			var best := PackedInt32Array([0, 0, 0, 0, 0, 0, 0])
			for code in parts:
				if code > 0 and scored[code] > 0:
					var rest := R.remaining(n, parts[code])
					best[rest] = maxi(best[rest], scored[code])
			var id := 0
			var ways := factorial
			for rest in range(1, 7):
				id = id * 200 + best[rest] / R.STEP
			if id == 0:
				return
			var run := 1
			for i in range(1, n):
				run = run + 1 if dice[i] == dice[i - 1] else 1
				ways /= run
			if groups.has(id):
				groups[id][0] += ways
			else:
				groups[id] = [ways, best])
		var flat := PackedFloat64Array()
		for g in groups.values():
			var options: Array = range(1, 7).filter(func(rest: int) -> bool: return g[1][rest] > 0)
			flat.append_array([g[0] / pow(6, n), options.size()])
			for rest in options:
				flat.append_array([rest, g[1][rest] / R.STEP])
		out.append(flat)
	if _roll_cache.size() > 12:
		_roll_cache.clear()
	_roll_cache[key] = [out, scored]
	return out


static func _key(rules: Dictionary) -> String:
	return str([rules["ones"], rules["more"], rules["straight"], rules["pairs"], rules["triplets"], rules["fourtwo"]])


static func _each_roll(n: int, from: int, dice: Array, visit: Callable) -> void:
	if dice.size() == n:
		visit.call(dice)
		return
	for d in range(from, 7):
		_each_roll(n, d, dice + [d], visit)
