extends RefCounted
# Builds reproducible Region Digits puzzles from a seed. Pure logic.
# 1. Cut the board into connected regions of 2 to 5 cells (a few singletons when forced).
# 2. Fill a full answer that follows every rule.
# 3. Remove clues in a seeded order while the answer stays unique, down to the target.

const Grid := preload("res://scripts/suguru/grid.gd")
const Solver := preload("res://scripts/suguru/solver.gd")

const ATTEMPTS := 600
const FILL_BUDGET := 2000
# Mostly 3 to 5 cells: every region holds a 1, and no two 1s may touch, so long
# runs of tiny regions leave no legal answer (checked by tests/test_generator.gd).
const REGION_SIZES := [3, 4, 4, 5, 5, 5]


# Returns a puzzle dictionary, or {} when no cut fits within ATTEMPTS tries (boards above
# 7x7 were not tested). Callers must handle the empty result.
static func generate(w: int, h: int, seed_value: int, target_clues: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for _attempt in range(ATTEMPTS):
		var regions := _random_regions(w, h, rng)
		if regions.is_empty():
			continue
		var solution := _fill(w, h, regions, rng)
		if solution.is_empty():
			continue
		return _thin(w, h, regions, solution, target_clues, rng)
	return {}


static func _random_regions(w: int, h: int, rng: RandomNumberGenerator) -> Array:
	var n := w * h
	var regions: Array = []
	regions.resize(n)
	regions.fill(-1)
	var order := _indices(n)
	_shuffle(order, rng)
	var next_id := 0
	for seed_cell in order:
		if int(regions[seed_cell]) != -1:
			continue
		var target: int = REGION_SIZES[rng.randi_range(0, REGION_SIZES.size() - 1)]
		var cells: Array = [seed_cell]
		regions[seed_cell] = next_id
		while cells.size() < target:
			var frontier: Array = []
			for cell in cells:
				for step in _orthogonal(w, h, cell):
					if int(regions[step]) == -1 and not frontier.has(step):
						frontier.append(step)
			if frontier.is_empty():
				break
			var pick: int = frontier[rng.randi_range(0, frontier.size() - 1)]
			regions[pick] = next_id
			cells.append(pick)
		next_id += 1
	# Digit 1 appears once per region and may not touch itself, so the region count is
	# capped by the largest set of cells with no two touching (king moves).
	var bound := int((w + 1) / 2) * int((h + 1) / 2)
	if next_id > bound:
		return []
	return regions


static func _fill(w: int, h: int, regions: Array, rng: RandomNumberGenerator) -> Array:
	var values: Array = []
	values.resize(w * h)
	values.fill(0)
	var sizes := Grid.region_sizes(regions)
	var budget := [FILL_BUDGET]
	if _place(w, h, regions, sizes, values, rng, budget):
		return values.duplicate()
	return []


static func _place(w: int, h: int, regions: Array, sizes: Dictionary, values: Array, rng: RandomNumberGenerator, budget: Array) -> bool:
	budget[0] -= 1
	if budget[0] < 0:
		return false
	# Most-constrained blank cell first, so dead ends show up early.
	var best := -1
	var best_options: Array = []
	for i in range(values.size()):
		if int(values[i]) != 0:
			continue
		var options: Array = []
		for v in range(1, int(sizes[regions[i]]) + 1):
			if not Grid.conflicts(w, h, regions, values, i, v):
				options.append(v)
		if options.is_empty():
			return false
		if best == -1 or options.size() < best_options.size():
			best = i
			best_options = options
	if best == -1:
		return true
	_shuffle(best_options, rng)
	for v in best_options:
		values[best] = v
		if _place(w, h, regions, sizes, values, rng, budget):
			return true
	values[best] = 0
	return false


static func _thin(w: int, h: int, regions: Array, solution: Array, target_clues: int, rng: RandomNumberGenerator) -> Dictionary:
	var givens: Array = solution.duplicate()
	var order := _indices(w * h)
	_shuffle(order, rng)
	var clues := w * h
	for i in order:
		if clues <= target_clues:
			break
		var keep := int(givens[i])
		givens[i] = 0
		var trial := {"w": w, "h": h, "regions": regions, "givens": givens, "solution": solution}
		if int(Solver.count_solutions(trial, 2)["count"]) == 1:
			clues -= 1
		else:
			givens[i] = keep
	return {"w": w, "h": h, "regions": regions, "givens": givens, "solution": solution}


static func _orthogonal(w: int, h: int, index: int) -> Array:
	var out: Array = []
	var x := index % w
	var y := int(index / w)
	for step in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
		var nx: int = x + int(step[0])
		var ny: int = y + int(step[1])
		if nx >= 0 and ny >= 0 and nx < w and ny < h:
			out.append(ny * w + nx)
	return out


static func _indices(n: int) -> Array:
	var out: Array = []
	for i in range(n):
		out.append(i)
	return out


static func _shuffle(items: Array, rng: RandomNumberGenerator) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = items[i]
		items[i] = items[j]
		items[j] = tmp
