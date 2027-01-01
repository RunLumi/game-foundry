extends SceneTree
## Makes boards: a random answer, random cages, and only what logic.gd finishes without a guess.
##   godot --headless --script res://dev/make_boards.gd -- <size> <count> <seed> <out.txt> <seconds>
## One line per board: score <tab> clue <tab> lock <tab> group <tab> board (the format of boards.gd).
const Rules = preload("res://scripts/rules.gd")
const Logic = preload("res://scripts/logic.gd")
const MOST_PRODUCT := 420  # nobody should need paper for a clue
const LETTERS := "abcdefghijklmnopqrstuvwxyz"
## How often a cage has 1, 2, 3 or 4 squares, by size of the board.
const WEIGHTS := {5: [4, 50, 40, 6], 6: [3, 45, 38, 14], 7: [3, 42, 38, 17]}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() != 5:
		printerr("usage: <size> <count> <seed> <out.txt> <seconds>")
		quit(1)
		return
	var n := int(a[0])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(a[2])
	var out := FileAccess.open(a[3], FileAccess.WRITE)
	if out == null:
		printerr("cannot write ", a[3])
		quit(1)
		return
	var made := 0
	var tried := 0
	var stop := Time.get_ticks_msec() + int(a[4]) * 1000
	while made < int(a[1]) and Time.get_ticks_msec() < stop:
		tried += 1
		var answer := _answer(n, rng)
		var level := {"size": n, "cages": _cages(n, answer, rng)}
		if level["cages"].size() > 26 or level["cages"].filter(func(c: Dictionary) -> bool: return c["op"] == "=").size() > 2:
			continue
		var result := Logic.solve(level)
		if not result["solved"]:
			continue
		assert(result["grid"] == answer)
		out.store_line("%d\t%d\t%d\t%d\t%s" % [result["score"], result["clue"], result["lock"], result["group"], _pack(level, answer)])
		made += 1
	print("size %d seed %s: %d boards of %d tried" % [n, a[2], made, tried])
	quit()


func _answer(n: int, rng: RandomNumberGenerator) -> Array:
	var grid: Array = []
	_grow(n, grid, rng)
	return grid


## Square by square in a random order of numbers; steps back when a square has none left.
func _grow(n: int, grid: Array, rng: RandomNumberGenerator) -> bool:
	var at := grid.size()
	if at == n * n:
		return true
	var free := range(1, n + 1)
	for other in at:
		if other / n == at / n or other % n == at % n:
			free.erase(grid[other])
	while not free.is_empty():
		grid.append(free.pop_at(rng.randi_range(0, free.size() - 1)))
		if _grow(n, grid, rng):
			return true
		grid.pop_back()
	return false


func _cages(n: int, answer: Array, rng: RandomNumberGenerator) -> Array:
	var free := {}
	for cell in n * n:
		free[cell] = true
	var cages: Array = []
	for cell in n * n:
		if not free.has(cell):
			continue
		var want := _pick(WEIGHTS[n], rng) + 1
		var cells: Array = [cell]
		free.erase(cell)
		while cells.size() < want:
			var edge: Array = []
			for c in cells:
				for d in [[0, 1], [1, 0], [0, -1], [-1, 0]]:
					var r: int = c / n + d[0]
					var k: int = c % n + d[1]
					if r >= 0 and r < n and k >= 0 and k < n and free.has(r * n + k) and not edge.has(r * n + k):
						edge.append(r * n + k)
			if edge.is_empty():
				break
			var next: int = edge[rng.randi_range(0, edge.size() - 1)]
			cells.append(next)
			free.erase(next)
		cells.sort()
		cages.append(_clue(cells, answer, rng))
	return cages


func _pick(weights: Array, rng: RandomNumberGenerator) -> int:
	var roll := rng.randi_range(1, weights.reduce(func(s: int, w: int) -> int: return s + w, 0))
	for i in weights.size():
		roll -= weights[i]
		if roll <= 0:
			return i
	return 0


func _clue(cells: Array, answer: Array, rng: RandomNumberGenerator) -> Dictionary:
	var v: Array = cells.map(func(c: int) -> int: return answer[c])
	if v.size() == 1:
		return {"cells": cells, "op": "=", "target": v[0]}
	var total: int = v.reduce(func(s: int, x: int) -> int: return s + x, 0)
	var product: int = v.reduce(func(s: int, x: int) -> int: return s * x, 1)
	var ops: Array = ["+", "×"] if product <= MOST_PRODUCT else ["+"]
	if v.size() == 2:
		ops = ["+", "×", "−", "−"]
		if maxi(v[0], v[1]) % mini(v[0], v[1]) == 0:
			ops = ["÷", "÷", "÷", "×", "−"]
	var op: String = ops[rng.randi_range(0, ops.size() - 1)]
	var target: int = {"+": total, "×": product, "−": absi(v[0] - v[-1]), "÷": maxi(v[0], v[-1]) / mini(v[0], v[-1])}[op]
	return {"cells": cells, "op": op, "target": target}


func _pack(level: Dictionary, answer: Array) -> String:
	var map: Array = answer.duplicate()
	var clues: PackedStringArray = []
	for i in level["cages"].size():
		var cage: Dictionary = level["cages"][i]
		clues.append(str(cage["target"]) + {"+": "+", "×": "x", "−": "-", "÷": "/", "=": "="}[cage["op"]])
		for c in cage["cells"]:
			map[c] = LETTERS[i]
	return "%s|%s|%s" % ["".join(map), ",".join(clues), "".join(answer)]
