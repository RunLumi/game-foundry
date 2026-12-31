extends RefCounted
## What may lie on the table: a set (three or four tiles of one number, each colour once) or a run (three
## or more numbers in a row in one colour; 1 is low only). A lemon stands for any missing tile.

const Tiles = preload("res://scripts/tiles.gd")


## Reads a group in any order. {} when it is not one; else the tiles in order, what each stands for
## ([colour, number]) and the sum of those numbers.
static func read(ids: Array) -> Dictionary:
	if ids.size() < 3 or ids.size() > Tiles.TOP:
		return {}
	var lemons: Array = []
	var plain: Array = []
	for id in ids:
		if Tiles.is_lemon(id):
			lemons.append(id)
		else:
			plain.append(id)
	if plain.is_empty():
		return {}
	var a := _as_set(plain, lemons)
	var b := _as_run(plain, lemons)
	if a.is_empty():
		return b
	return a if b.is_empty() or int(a["sum"]) >= int(b["sum"]) else b


static func is_good(ids: Array) -> bool:
	return not read(ids).is_empty()


static func _as_set(plain: Array, lemons: Array) -> Dictionary:
	if plain.size() + lemons.size() > Tiles.COLORS:
		return {}
	var num := Tiles.number(plain[0])
	var by_color := {}
	for id in plain:
		if Tiles.number(id) != num or by_color.has(Tiles.color(id)):
			return {}
		by_color[Tiles.color(id)] = id
	var order: Array = []
	var stands: Array = []
	var spare := lemons.duplicate()
	for c in Tiles.COLORS:
		if by_color.has(c):
			order.append(by_color[c])
		elif not spare.is_empty():
			order.append(spare.pop_front())
		else:
			continue
		stands.append([c, num])
	return {"kind": "set", "tiles": order, "as": stands, "sum": num * order.size()}


static func _as_run(plain: Array, lemons: Array) -> Dictionary:
	var col := Tiles.color(plain[0])
	var by_number := {}
	var low := 99
	var high := 0
	for id in plain:
		var n := Tiles.number(id)
		if Tiles.color(id) != col or by_number.has(n):
			return {}
		by_number[n] = id
		low = mini(low, n)
		high = maxi(high, n)
	var spare := lemons.size() - (high - low + 1 - plain.size())
	if spare < 0:
		return {}
	# Lemons that fill no gap go on at the high end, then at the low one.
	while spare > 0:
		if high < Tiles.TOP:
			high += 1
		elif low > 1:
			low -= 1
		else:
			return {}
		spare -= 1
	var order: Array = []
	var stands: Array = []
	var left := lemons.duplicate()
	var sum := 0
	for n in range(low, high + 1):
		order.append(by_number[n] if by_number.has(n) else left.pop_front())
		stands.append([col, n])
		sum += n
	return {"kind": "run", "tiles": order, "as": stands, "sum": sum}
