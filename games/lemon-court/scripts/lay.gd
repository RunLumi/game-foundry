extends RefCounted
## How groups are put in order on the table. Pure.

const Tiles = preload("res://scripts/tiles.gd")
const Groups = preload("res://scripts/groups.gd")
const Solver = preload("res://scripts/solver.gd")


## The same groups in an order that keeps each as near as can be to where most of its tiles were.
static func in_old_places(after: Array, before: Array) -> Array:
	var from := {}
	for i in before.size():
		for id in before[i]:
			from[id] = i
	var keyed: Array = []
	for k in after.size():
		var votes := {}
		for id in after[k]:
			if from.has(id):
				votes[from[id]] = int(votes.get(from[id], 0)) + 1
		var at := 100000
		var most := 0
		for i in votes:
			if votes[i] > most or (votes[i] == most and i < at):
				most = votes[i]
				at = i
		keyed.append([at * 1000 + k, after[k]])
	keyed.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return keyed.map(func(p: Array) -> Array: return p[1])


## Tiles in order. When they are no group but can be split into good ones, they are.
static func tidy(g: Array) -> Array:
	var read := Groups.read(g)
	if not read.is_empty():
		return [read["tiles"]]
	if g.size() >= 6:
		var s := Solver.solve(g, [])
		if not s.is_empty():
			return s["groups"]
	return [Tiles.sorted(g, false)]


## The same groups, in whatever order?
static func same(a: Array, b: Array) -> bool:
	return _key(a) == _key(b)


static func _key(table: Array) -> Array:
	var out: Array = table.map(func(g: Array) -> String:
		var s := g.duplicate()
		s.sort()
		return str(s))
	out.sort()
	return out
