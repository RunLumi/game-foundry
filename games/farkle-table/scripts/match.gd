extends "res://scripts/race.gd"
## A match in the app. The player always sits in seat 0; others are computers or people on this phone.
## Keeps an account of every turn: what the dice brought and what the choices cost, in points, measured
## against the exact value of each choice (odds.gd).

const Dice = preload("res://scripts/dice.gd")
const Odds = preload("res://scripts/odds.gd")
const PERSON := -1
## Computers: Cora, Sam and Ben take the most points and stop at a number; Vera plays the odds.
const STOPS := [350, 550, 800, 0]
const VERA := 3
const ROOM := 3000  # from here to the goal, points beyond it count for nothing

var seed_no := 1
var streams: Array = []     # whose dice each seat rolls: its own, or another's in a replay
var brains: Array = []      # PERSON or a computer's number
var replay := false
var traced := true          # false for a match begun in version 1.0, whose dice came from no seed
var dice: Array = []
var left := 6
var points := 0
var roll_no := 0
var kept: Array = []        # dice set aside since the last time all six were free
var luck: Array = []        # points the dice brought above or below an average turn
var slips: Array = []       # points the choices cost, against the best choice each time
var worst: Dictionary = {}  # the player's dearest choice
var turn_slips := 0.0
var _odds: Odds
var _odds_key: Array = []


func start(rules: Dictionary, who: Array, number: int = 0) -> void:
	house = R.clean(rules)
	brains = who.duplicate()
	seats = []
	luck = []
	slips = []
	streams = []
	for i in brains.size():
		seats.append(new_seat())
		luck.append(0.0)
		slips.append(0.0)
		streams.append(i)
	seed_no = number if number > 0 else Dice.new_seed()
	replay = false
	traced = true
	worst = {}
	log = []
	seat = 0
	final_from = -1
	winner = -1
	_fresh_turn()


## The same match again with everybody's dice one chair further: the player gets the dice of `chair`.
func start_swapped(chair: int) -> void:
	var number := seed_no
	var old := streams.duplicate()
	start(house, brains, number)
	streams = old
	streams[0] = old[chair]
	streams[chair] = old[0]
	replay = true


func _fresh_turn() -> void:
	dice = []
	left = 6
	points = 0
	roll_no = 0
	kept = []
	turn_slips = 0.0


func is_computer(i: int = seat) -> bool:
	return brains[i] != PERSON


func odds() -> Odds:
	var need := needed()
	var room := R.MAX_SCORE
	var aim := Odds.MOST
	if is_final():
		need = maxi(need, chase())
		aim = Odds.REACH
	elif house["last"] == 0 and house["goal"] - seats[seat]["score"] <= ROOM:
		room = house["goal"] - seats[seat]["score"]
	var key := [house, need, room, aim]
	if key != _odds_key:
		_odds = Odds.new(house, need, room, aim)
		_odds_key = [house.duplicate(), need, room, aim]
	return _odds


## Rolls the free dice. Returns false when that is a farkle; the turn is then over.
func roll() -> bool:
	dice = Dice.roll(seed_no, streams[seat], seats[seat]["turns"], roll_no, left)
	roll_no += 1
	return R.has_score(dice, house)


func farkle() -> Array:
	return _end(0)


## Sets dice aside. Returns their points, 0 when the choice is not allowed.
func keep(mask: int, then_bank: bool) -> int:
	var chosen := R.subset(dice, mask)
	var gained := R.score(chosen, house)
	if gained == 0 or (then_bank and not can_bank(points + gained)):
		return 0
	var rest := R.remaining(dice.size(), chosen.size())
	_judge(odds().choices(dice, points), points + gained, rest, then_bank)
	points += gained
	if rest == 6 and not then_bank:
		kept = []
	else:
		kept.append_array(chosen)
	left = rest
	dice = []
	return gained


func bank() -> Array:
	return _end(points)


func _judge(options: Array, total: int, rest: int, then_bank: bool) -> void:
	var best: Dictionary = options[0]
	var got: float = odds().bank(total) if then_bank else odds().worth(rest, total)
	var cost := maxf(0.0, best["value"] - got)
	if is_final():
		return
	turn_slips += cost
	if seat == 0 and cost > float(worst.get("cost", 20.0)):
		worst = {"cost": cost, "dice": dice.duplicate(), "total": total, "rest": rest, "banked": then_bank,
			"best_mask": best["mask"], "best_total": best["total"], "best_rest": best["rest"], "best_bank": best["bank"] >= best["roll"]}


func _end(gain: int) -> Array:
	if not is_final():
		var exact := odds()
		luck[seat] += exact.bank(gain) - exact.worth(6, 0) + turn_slips
		slips[seat] += turn_slips
	var entry := finish(gain)
	_fresh_turn()
	return entry


## What the computer in this seat does with the dice on the table: {"mask", "bank"}.
func decide() -> Dictionary:
	var exact := odds()
	if brains[seat] == VERA:
		var top: Dictionary = exact.choices(dice, points)[0]
		return {"mask": top["mask"], "bank": can_bank(top["total"]) and top["bank"] >= top["roll"]}
	var most: Dictionary = exact.choices(dice, points)[0]
	for c in exact.choices(dice, points):
		if c["points"] > most["points"]:
			most = c
	var total: int = most["total"]
	var rest: int = most["rest"]
	var stop := float(STOPS[brains[seat]])
	if rest <= 2:
		stop *= 0.55
	elif rest >= 5:
		stop *= 1.5
	if is_final():
		stop = chase()
	elif house["last"] == 0:
		stop = minf(stop, house["goal"] - seats[seat]["score"])
	return {"mask": most["mask"], "bank": can_bank(total) and total >= stop}


func to_dict() -> Dictionary:
	var out := race_dict()
	out.merge({"seed": seed_no, "streams": streams, "brains": brains, "replay": replay, "traced": traced, "dice": dice,
		"left": left, "points": points, "roll_no": roll_no, "kept": kept, "luck": luck, "slips": slips, "worst": worst,
		"turn_slips": turn_slips})
	return out


func from_dict(v: Variant) -> bool:
	if not v is Dictionary or not v.get("brains") is Array or not v.get("seats") is Array:
		return false
	var n: int = v["brains"].size()
	if n < 2 or n > 4 or v["seats"].size() != n or not race_from(v, 4):
		return false
	brains = v["brains"].map(func(x: Variant) -> int: return whole(x, PERSON, VERA, PERSON))
	brains[0] = PERSON
	streams = range(n)
	var theirs: Variant = v.get("streams")
	if theirs is Array and theirs.size() == n:
		var read: Array = theirs.map(func(x: Variant) -> int: return whole(x, 0, n - 1))
		var sorted := read.duplicate()
		sorted.sort()
		if sorted == range(n):
			streams = read
	seed_no = maxi(1, whole(v.get("seed"), 0, Dice.SEED_MAX))
	replay = v.get("replay") == true
	traced = v.get("traced") == true
	luck = _numbers(v.get("luck"), n)
	slips = _numbers(v.get("slips"), n)
	worst = _worst(v.get("worst"))
	turn_slips = _number(v.get("turn_slips"))
	left = whole(v.get("left"), 1, 6, 6)
	points = whole(v.get("points"), 0, R.MAX_SCORE)
	points -= points % R.STEP
	roll_no = whole(v.get("roll_no"), 0, 1000)
	kept = faces(v.get("kept"))
	dice = faces(v.get("dice"))
	# Dice that are on the table must fit the turn; a broken turn starts again rather than paying out.
	if not dice.is_empty() and (dice.size() != left or not R.has_score(dice, house)):
		_fresh_turn()
	return true


static func _number(v: Variant) -> float:
	return clampf(float(v), -1e6, 1e6) if (v is float or v is int) and is_finite(v) else 0.0


static func _numbers(v: Variant, n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append(_number(v[i]) if v is Array and v.size() == n else 0.0)
	return out


static func _worst(v: Variant) -> Dictionary:
	if not v is Dictionary or faces(v.get("dice")).is_empty():
		return {}
	var count := faces(v["dice"]).size()
	return {"cost": _number(v.get("cost")), "dice": faces(v["dice"]), "total": whole(v.get("total"), 0, R.MAX_SCORE),
		"rest": whole(v.get("rest"), 1, 6, 6), "banked": v.get("banked") == true, "best_mask": whole(v.get("best_mask"), 1, (1 << count) - 1, 1),
		"best_total": whole(v.get("best_total"), 0, R.MAX_SCORE), "best_rest": whole(v.get("best_rest"), 1, 6, 6), "best_bank": v.get("best_bank") == true}
