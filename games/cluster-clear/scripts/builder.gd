extends RefCounted
## Builds a full tray backwards from an empty one, so that every tray can be emptied.
##
## Each step puts one group into the tray and pushes the pieces above it up (or opens a new
## column and pushes the columns to its right along). The group is kept only if tapping it
## would take exactly those pieces and give back the tray from before. Played in the opposite
## order, the steps are therefore one way to empty the tray: `way` is that list of taps.
##
## The same size, kinds and seed always give the same tray in one version of the engine.

const Rules = preload("res://scripts/rules.gd")

## How often each group size is put in.
const SIZES: Array[int] = [2, 2, 2, 3, 3, 3, 4, 4, 5]
const ATTEMPTS := 600
const TRIES_PER_STEP := 80
## A tray with a bigger group than this at the start is thrown away: it would play itself.
const MAX_FIRST_GROUP := 9
## Every kind a tray uses appears at least this often.
const MIN_PER_KIND := 4


## {"board": Array, "way": Array[Vector2i]}, or {} when no tray could be made.
static func build(width: int, height: int, kinds: int, seed_value: int) -> Dictionary:
	if width < 2 or height < 2 or kinds < 2 or kinds > Rules.KINDS or width * height < kinds * MIN_PER_KIND:
		return {}
	var rng := RandomNumberGenerator.new()
	for attempt in ATTEMPTS:
		rng.seed = seed_value * 100003 + attempt
		var made := _attempt(width, height, kinds, rng)
		if not made.is_empty() and _good(made["board"], kinds):
			return made
	return {}


static func _good(board: Array, kinds: int) -> bool:
	var n := Rules.counts(board)
	for kind in kinds:
		if n[kind] < MIN_PER_KIND:
			return false
	for group in Rules.groups(board):
		if (group as Array).size() > MAX_FIRST_GROUP:
			return false
	return true


static func _attempt(width: int, height: int, kinds: int, rng: RandomNumberGenerator) -> Dictionary:
	var board: Array = []
	var taps: Array[Vector2i] = []
	var total := width * height
	var filled := 0
	while filled < total:
		var placed := false
		for _try in TRIES_PER_STEP:
			var size := mini(SIZES[rng.randi_range(0, SIZES.size() - 1)], total - filled)
			# One cell left over could never be filled: a group has at least two.
			if total - filled - size == 1:
				size += 1 if size < 5 else -1
			var step := _insert(board, width, height, kinds, size, rng)
			if step.is_empty() or not _fillable(step["board"], width, height):
				continue
			board = step["board"]
			taps.append(step["cell"])
			filled += size
			placed = true
			break
		if not placed:
			return {}
	taps.reverse()
	return {"board": board, "way": taps}


## No column may be left with a single free place that nothing can reach.
static func _fillable(board: Array, width: int, height: int) -> bool:
	if board.size() < width:
		return true
	for x in board.size():
		if height - (board[x] as Array).size() != 1:
			continue
		var left := height - (board[x - 1] as Array).size() if x > 0 else 0
		var right := height - (board[x + 1] as Array).size() if x + 1 < board.size() else 0
		if left == 0 and right == 0:
			return false
	return true


## Puts one group of `size` pieces in: {"board": Array, "cell": a cell of the group} or {}.
static func _insert(board: Array, width: int, height: int, kinds: int, size: int, rng: RandomNumberGenerator) -> Dictionary:
	var next := Rules.copy(board)
	# Runs of pieces in neighbouring columns: how many pieces each column gets.
	var spread := rng.randi_range(1, mini(3, size))
	var lengths: Array[int] = []
	for i in spread:
		lengths.append(1)
	for _i in size - spread:
		lengths[rng.randi_range(0, spread - 1)] += 1
	var first := 0
	if next.size() < width and (next.size() < spread or rng.randf() < 0.45):
		# Open one new column somewhere; the run that goes into it starts at the bottom.
		var at := rng.randi_range(0, next.size())
		next.insert(at, [])
		first = at - rng.randi_range(0, spread - 1)
	else:
		first = rng.randi_range(0, next.size() - 1)
	first = clampi(first, 0, maxi(next.size() - spread, 0))
	if next.size() < spread:
		return {}
	var starts: Array[int] = []
	for i in spread:
		var column: Array = next[first + i]
		if column.size() + lengths[i] > height:
			return {}
		var low := 0
		var high := column.size()
		if i > 0:
			# The run has to touch the one to its left: their rows overlap.
			low = maxi(low, starts[i - 1] - lengths[i] + 1)
			high = mini(high, starts[i - 1] + lengths[i - 1] - 1)
		if low > high:
			return {}
		starts.append(rng.randi_range(low, high))
	var order: Array[int] = []
	for kind in kinds:
		order.insert(rng.randi_range(0, order.size()), kind)
	for kind in order:
		var tried := Rules.copy(next)
		for i in spread:
			var column: Array = tried[first + i]
			for _n in lengths[i]:
				column.insert(starts[i], kind)
		var empty := false
		for column in tried:
			if (column as Array).is_empty():
				empty = true
		if empty:
			return {}
		var cell := Vector2i(first, starts[0])
		if Rules.group_at(tried, cell).size() == size:
			return {"board": tried, "cell": cell}
	return {}
