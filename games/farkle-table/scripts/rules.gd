extends RefCounted
## Scoring for Farkle Table under any family's rules. Pure functions; `house` is a Dictionary from
## preset() or clean(). The computers, the hint, the odds and the score pad all use this file, so a
## changed rule changes everything at once.

## Exact number of rolls without a score among the 6^n rolls, under rules that score 1s, 5s, three
## of a kind, a straight and three pairs (tests/test_rules.gd counts them again).
const BUST_COUNTS := [0, 4, 16, 60, 204, 600, 1080]
const STEP := 50  # every score is a multiple of this
const MAX_SCORE := 100000

## What each rule may be set to. The first value is not always the default: see PRESETS.
const CHOICES := {
	"goal": [3000, 5000, 10000],
	"open": [0, 300, 350, 500, 1000],
	"last": [0, 1],
	"ones": [1000, 300],
	"more": ["add", "double", "fixed"],
	"straight": [0, 1000, 1500, 2500, 3000],
	"pairs": [0, 500, 750, 1000, 1500],
	"triplets": [0, 1500, 2500],
	"fourtwo": [0, 750, 1500],
	"strikes": [0, 500, 1000],
}
## "table" is what version 1.0 played. "bonus" is the other common way: 500 to get on the board, flat
## bonuses for four, five and six alike, and one last turn for everybody.
const PRESETS := {
	"table": {"goal": 10000, "open": 0, "last": 0, "ones": 1000, "more": "add", "straight": 1500, "pairs": 1500, "triplets": 0, "fourtwo": 0, "strikes": 0},
	"bonus": {"goal": 10000, "open": 500, "last": 1, "ones": 300, "more": "fixed", "straight": 1500, "pairs": 1500, "triplets": 2500, "fourtwo": 1500, "strikes": 0},
}
const FIXED := [0, 0, 0, 0, 1000, 2000, 3000]


static func preset(name: String) -> Dictionary:
	return (PRESETS[name] as Dictionary).duplicate()


## A saved or shared rule set with everything unknown replaced by the table's rule.
static func clean(v: Variant) -> Dictionary:
	var out := preset("table")
	if v is Dictionary:
		for key in CHOICES:
			var x: Variant = v.get(key)
			if x is float and x == int(x):
				x = int(x)
			if typeof(x) == typeof(out[key]) and x in CHOICES[key]:
				out[key] = x
	return out


## The preset these rules are, whatever the goal; "" when they are somebody's own.
static func preset_of(house: Dictionary) -> String:
	for name in PRESETS:
		var same := true
		for key in CHOICES:
			same = same and (key == "goal" or house[key] == PRESETS[name][key])
		if same:
			return name
	return ""


## How often each number shows; index 0 is unused. Empty when a value is no die.
static func counts(dice: Array) -> Array:
	var out := [0, 0, 0, 0, 0, 0, 0]
	for d in dice:
		if not d is int or d < 1 or d > 6:
			return []
		out[d] += 1
	return out


## n dice of one number, all of them used as one combination.
static func alike(face: int, n: int, house: Dictionary) -> int:
	if n < 3:
		return 0
	var three: int = house["ones"] if face == 1 else face * 100
	match String(house["more"]):
		"double":
			return three << (n - 3)
		"fixed":
			return three if n == 3 else FIXED[n]
	return three * (n - 2)


## The most points these dice give when every one of them has to score; 0 when one does not.
static func score(dice: Array, house: Dictionary) -> int:
	return int(best_split(dice, house)["points"])


## The same with its parts: {"points", "parts": [{"kind", "face", "n", "points"}]}.
static func best_split(dice: Array, house: Dictionary) -> Dictionary:
	var none := {"points": 0, "parts": []}
	if dice.is_empty() or dice.size() > 6:
		return none
	var c := counts(dice)
	if c.is_empty():
		return none
	var found := none
	if dice.size() == 6:
		for special in _specials(c, house):
			if special["points"] > found["points"]:
				found = {"points": special["points"], "parts": [special]}
	var total := 0
	var parts: Array = []
	for face in range(1, 7):
		var split := _face_split(face, c[face], house)
		if c[face] > 0 and split.is_empty():
			return found
		for part in split:
			total += int(part["points"])
			parts.append(part)
	return {"points": total, "parts": parts} if total >= int(found["points"]) else found


static func _specials(c: Array, house: Dictionary) -> Array:
	var out: Array = []
	if c.count(1) == 6:
		out.append({"kind": "straight", "face": 0, "n": 6, "points": house["straight"]})
	if c.count(2) == 3:
		out.append({"kind": "pairs", "face": 0, "n": 6, "points": house["pairs"]})
	if c.count(3) == 2:
		out.append({"kind": "triplets", "face": 0, "n": 6, "points": house["triplets"]})
	if c.count(4) == 1 and c.count(2) == 1:
		out.append({"kind": "fourtwo", "face": 0, "n": 6, "points": house["fourtwo"]})
	return out


## The best use of n dice of one number on their own; [] when they cannot all score.
static func _face_split(face: int, n: int, house: Dictionary) -> Array:
	var single := 100 if face == 1 else (50 if face == 5 else 0)
	var best: Array = []
	var points := 0
	if single > 0 and n > 0:
		best = [{"kind": "single", "face": face, "n": n, "points": single * n}]
		points = single * n
	for k in range(3, n + 1):
		if single == 0 and k != n:
			continue
		var total := alike(face, k, house) + single * (n - k)
		if total >= points:
			points = total
			best = [{"kind": "alike", "face": face, "n": k, "points": alike(face, k, house)}]
			if n > k:
				best.append({"kind": "single", "face": face, "n": n - k, "points": single * (n - k)})
	return best


static func subset(dice: Array, mask: int) -> Array:
	var out: Array = []
	for i in dice.size():
		if mask & (1 << i):
			out.append(dice[i])
	return out


static func has_score(dice: Array, house: Dictionary) -> bool:
	var c := counts(dice)
	if c.is_empty():
		return false
	if c[1] > 0 or c[5] > 0:
		return true
	if c.max() >= 3:
		return true
	return score(dice, house) > 0


## Which dice can be part of a scoring choice.
static func scoring(dice: Array, house: Dictionary) -> Array:
	var c := counts(dice)
	var out: Array = []
	var whole := dice.size() == 6 and score(dice, house) > 0
	for d in dice:
		out.append(whole or d == 1 or d == 5 or c[d] >= 3)
	return out


## The choice with the most points: {"mask", "score"}.
static func best(dice: Array, house: Dictionary) -> Dictionary:
	var out := {"mask": 0, "score": 0}
	for mask in range(1, 1 << dice.size()):
		var points := score(subset(dice, mask), house)
		if points > out["score"]:
			out = {"mask": mask, "score": points}
	return out


## Dice for the next roll: all six again when every die scored.
static func remaining(total: int, kept: int) -> int:
	return 6 if total == kept else total - kept


static func bust_probability(n: int, house: Dictionary) -> float:
	if n < 1 or n > 6:
		return 0.0
	if n < 6 or (house["straight"] > 0 and house["pairs"] > 0 and house["fourtwo"] == 0):
		return BUST_COUNTS[n] / pow(6, n)
	# With six dice, three pairs without a 1 or 5 (360 rolls) farkle when the house gives them
	# nothing. A straight always holds a 1, and four of a kind always scores.
	return (BUST_COUNTS[6] + (0 if house["pairs"] > 0 else 360)) / pow(6, 6)
