extends RefCounted
## One box from the first throw to the last, as data. It is a list of turns, [dice, plates]: with how many dice was
## thrown, and which plates went down for it (0: not chosen yet). Everything else is worked out from that, so a saved box
## is small and cannot disagree with itself.

const Rules = preload("res://scripts/rules.gd")
const Dice = preload("res://scripts/dice.gd")


## With `rolls` the totals are known beforehand (a puzzle); otherwise `seed` decides the dice.
static func open(size: int, seed_value: int, rolls: Array = []) -> Dictionary:
	return {"size": size, "seed": seed_value, "rolls": rolls, "turns": []}


static func known(b: Dictionary) -> bool:
	return not b["rolls"].is_empty()


static func total_of(b: Dictionary, turn: int) -> int:
	if known(b):
		return int(b["rolls"][turn]) if turn < b["rolls"].size() else 0
	return Dice.total(b["seed"], turn, int(b["turns"][turn][0]))


## The plates that stand before turn `turn`.
static func standing(b: Dictionary, turn: int = 999) -> int:
	var mask := Rules.full(b["size"])
	for t in b["turns"].slice(0, turn):
		mask ^= int(t[1])
	return mask


## Is a throw on the table that still wants plates?
static func waiting(b: Dictionary) -> bool:
	return not b["turns"].is_empty() and int(b["turns"][-1][1]) == 0


static func total(b: Dictionary) -> int:
	return total_of(b, b["turns"].size() - 1) if waiting(b) else 0


static func shut(b: Dictionary) -> bool:
	return standing(b) == 0


static func over(b: Dictionary) -> bool:
	return shut(b) or (waiting(b) and Rules.ways(b["size"], standing(b), total(b)).is_empty())


static func throw(b: Dictionary, dice: int) -> Dictionary:
	if over(b) or waiting(b) or (dice == 1 and not Rules.can_take_one(standing(b))):
		return b
	return _with(b, b["turns"] + [[dice, 0]])


static func put_down(b: Dictionary, plates: int) -> Dictionary:
	if not waiting(b) or not plates in Rules.ways(b["size"], standing(b), total(b)):
		return b
	var turns: Array = b["turns"].duplicate(true)
	turns[-1][1] = plates
	return _with(b, turns)


## Known rolls only: one choice back.
static func back(b: Dictionary) -> Dictionary:
	if not known(b) or b["turns"].size() < 2:
		return b
	var turns: Array = b["turns"].slice(0, b["turns"].size() - 1).duplicate(true)
	turns[-1][1] = 0
	return _with(b, turns)


static func _with(b: Dictionary, turns: Array) -> Dictionary:
	return {"size": b["size"], "seed": b["seed"], "rolls": b["rolls"], "turns": turns}


## The forecast that fits what is on the table: after a throw, the best that can still be made of it.
static func forecast(b: Dictionary) -> float:
	var up := standing(b)
	if not waiting(b):
		return Rules.forecast(b["size"], up)
	var g := Rules.best_way(b["size"], up, total(b))
	return Rules.forecast(b["size"], up ^ g) if g > 0 else float(Rules.points(up))


## What the harbour master leaves standing with the same dice. He always takes the best way and never sees what comes.
static func master(size: int, seed_value: int) -> int:
	var b := open(size, seed_value)
	while not over(b):
		b = throw(b, Rules.best_dice(size, standing(b)))
		if not over(b):
			b = put_down(b, Rules.best_way(size, standing(b), total(b)))
	return Rules.points(standing(b))


## Was it you or the dice? What was left = the forecast at the start + what the dice did + what the choices cost. Each
## choice is measured against the best one at that moment, so the sum is exact. `worst` is the most expensive turn, -1
## when every choice was the best one.
static func account(b: Dictionary) -> Dictionary:
	var size: int = b["size"]
	var cost := 0.0
	var worst := -1
	var most := 0.005
	var lines := []
	for i in b["turns"].size():
		var up := standing(b, i)
		var dice: int = b["turns"][i][0]
		var down: int = b["turns"][i][1]
		var sum := total_of(b, i)
		var by_dice := maxf(0.0, Rules.forecast_with(size, up, dice) - Rules.forecast(size, up))
		var best := Rules.best_way(size, up, sum)
		var by_plates := 0.0
		if down > 0:
			by_plates = maxf(0.0, Rules.forecast(size, up ^ down) - Rules.forecast(size, up ^ best))
		cost += by_dice + by_plates
		lines.append({"dice": dice, "total": sum, "down": down, "best": best, "best_dice": Rules.best_dice(size, up), "up": up,
			"cost": by_dice + by_plates, "by_dice": by_dice})
		if by_dice + by_plates > most:
			most = by_dice + by_plates
			worst = i
	var start := Rules.forecast(size, Rules.full(size))
	var left := Rules.points(standing(b))
	return {"start": start, "left": left, "choices": cost, "dice": left - start - cost, "worst": worst, "lines": lines}


## A saved box, or {} when it cannot have happened.
static func revive(v: Variant) -> Dictionary:
	if not v is Dictionary or not _whole(v.get("size")) or not int(v["size"]) in Rules.SIZES or not _whole(v.get("seed")) or not v.get("turns") is Array:
		return {}
	var rolls: Array = []
	if v.get("rolls") is Array:
		for r in v["rolls"]:
			if not _whole(r) or int(r) < 1 or int(r) > 12:
				return {}
			rolls.append(int(r))
	var b := open(int(v["size"]), int(v["seed"]), rolls)
	for t in v["turns"]:
		if not t is Array or t.size() != 2 or not _whole(t[0]) or not _whole(t[1]) or not int(t[0]) in [1, 2]:
			return {}
		if known(b) and b["turns"].size() >= rolls.size():
			return {}
		var then := throw(b, int(t[0]))
		if then == b:
			return {}
		b = then
		if int(t[1]) != 0:
			then = put_down(b, int(t[1]))
			if then == b:
				return {}
			b = then
	return b


static func _whole(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and absf(float(v)) < 9.0e15 and float(v) == floorf(float(v))
