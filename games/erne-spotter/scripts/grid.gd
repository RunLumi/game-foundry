extends RefCounted
## Builds a "corner": a few words from a priority list, crossed like a small crossword.
## Pure. The rules of a fair grid hold by construction and are checked again by runs():
## every run of two or more letters, across or down, is exactly one of the placed words, and
## all words are joined. The same list and seed give the same corner.

const ACROSS := Vector2i(1, 0)
const DOWN := Vector2i(0, 1)
const ATTEMPTS := 24
const STEADY := 6  # attempts that follow the priority order closely; the rest try other shapes


## `pool` is in priority order; pool[0] is always placed. Returns
## {"w", "h", "words": [{"word", "x", "y", "across"}]}; no words when the pool is empty.
static func build(pool: Array, target: int, max_w: int, max_h: int, seed_value: int) -> Dictionary:
	var usable: Array = pool.filter(func(w: String) -> bool: return w.length() >= 2 and w.length() <= maxi(max_w, max_h))
	if usable.is_empty():
		return {"w": 0, "h": 0, "words": []}
	var best: Dictionary = {}
	var best_score := -INF
	for attempt in ATTEMPTS:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value * 31 + attempt
		var order: Array = usable.duplicate()
		# The first attempt keeps the priority order. The next few let near neighbours swap places.
		# The rest shuffle everything after the first word, so a dead-end shape has a way out.
		if attempt >= STEADY:
			for i in range(order.size() - 1, 1, -1):
				var j := rng.randi_range(1, i)
				var held: String = order[i]
				order[i] = order[j]
				order[j] = held
		elif attempt > 0:
			for i in range(1, order.size() - 1):
				if rng.randf() < 0.35:
					var held: String = order[i]
					order[i] = order[i + 1]
					order[i + 1] = held
		var jitter := 1.0 if attempt < STEADY else 30.0
		var laid := _lay(order, target, max_w, max_h, attempt % 2 == 0, rng, jitter)
		var score := _score(laid, usable)
		if score > best_score:
			best_score = score
			best = laid
	return _normalised(best)


static func _score(laid: Dictionary, usable: Array) -> float:
	var score := 0.0
	for p in laid["words"]:
		# Words high in the list are worth more: a word that is due must not be passed over.
		score += 100.0 + 40.0 / (1.0 + usable.find(p["word"]))
	var letters := 0
	for p in laid["words"]:
		letters += String(p["word"]).length()
	score += 6.0 * (letters - laid["cells"].size())  # crossings
	var size: Vector2i = laid["max"] - laid["min"] + Vector2i.ONE
	score -= 0.2 * size.x * size.y + 0.5 * absi(size.x - size.y)
	return score


static func _lay(order: Array, target: int, max_w: int, max_h: int, first_across: bool, rng: RandomNumberGenerator, jitter: float) -> Dictionary:
	var state := {"cells": {}, "used": {}, "words": [], "min": Vector2i(999, 999), "max": Vector2i(-999, -999)}
	var first: String = order[0]
	var across := first_across
	if first.length() > (max_w if across else max_h):
		across = not across
	_put(state, first, Vector2i.ZERO, across)
	var waiting: Array = order.slice(1)
	var placed_one := true
	while placed_one and state["words"].size() < target:
		placed_one = false
		for word in waiting:
			var spot := _best_spot(state, word, max_w, max_h, rng, jitter)
			if spot.is_empty():
				continue
			_put(state, word, spot["at"], spot["across"])
			waiting.erase(word)
			placed_one = true
			break
	return state


static func _best_spot(state: Dictionary, word: String, max_w: int, max_h: int, rng: RandomNumberGenerator, jitter: float) -> Dictionary:
	var cells: Dictionary = state["cells"]
	var used: Dictionary = state["used"]
	var best := {}
	var best_score := -INF
	for p in state["words"]:
		if p["word"] == word or String(p["word"]).contains(word) or word.contains(p["word"]):
			return {}  # EDO inside EDDA would give itself away; one of the two waits
	for cell in cells:
		var letter: String = cells[cell]
		var bits: int = used[cell]
		if bits == 3:
			continue
		var across := bits == 2  # cross the other way
		var step := ACROSS if across else DOWN
		for i in word.length():
			if word[i] != letter:
				continue
			var at: Vector2i = cell - step * i
			var crossings := _fits(state, word, at, across, max_w, max_h)
			if crossings < 1:
				continue
			var end: Vector2i = at + step * (word.length() - 1)
			var lo := Vector2i(mini(state["min"].x, at.x), mini(state["min"].y, at.y))
			var hi := Vector2i(maxi(state["max"].x, end.x), maxi(state["max"].y, end.y))
			var size := hi - lo + Vector2i.ONE
			var score := 20.0 * crossings - size.x * size.y - 0.5 * absi(size.x - size.y) + rng.randf() * jitter
			if score > best_score:
				best_score = score
				best = {"at": at, "across": across}
	return best


## The number of crossings if the word may go there, or -1.
static func _fits(state: Dictionary, word: String, at: Vector2i, across: bool, max_w: int, max_h: int) -> int:
	var cells: Dictionary = state["cells"]
	var used: Dictionary = state["used"]
	var step := ACROSS if across else DOWN
	var side := DOWN if across else ACROSS
	var bit := 1 if across else 2
	var end: Vector2i = at + step * (word.length() - 1)
	if maxi(state["max"].x, end.x) - mini(state["min"].x, at.x) + 1 > max_w:
		return -1
	if maxi(state["max"].y, end.y) - mini(state["min"].y, at.y) + 1 > max_h:
		return -1
	if cells.has(at - step) or cells.has(end + step):
		return -1
	var crossings := 0
	for i in word.length():
		var c: Vector2i = at + step * i
		if cells.has(c):
			if cells[c] != word[i] or (int(used[c]) & bit) != 0:
				return -1
			crossings += 1
		elif cells.has(c + side) or cells.has(c - side):
			return -1
	return crossings


static func _put(state: Dictionary, word: String, at: Vector2i, across: bool) -> void:
	var step := ACROSS if across else DOWN
	for i in word.length():
		var c: Vector2i = at + step * i
		state["cells"][c] = word[i]
		state["used"][c] = int(state["used"].get(c, 0)) | (1 if across else 2)
		state["min"] = Vector2i(mini(state["min"].x, c.x), mini(state["min"].y, c.y))
		state["max"] = Vector2i(maxi(state["max"].x, c.x), maxi(state["max"].y, c.y))
	state["words"].append({"word": word, "x": at.x, "y": at.y, "across": across})


## Moves the corner to start at 0,0 and lists across words first, top to bottom.
static func _normalised(state: Dictionary) -> Dictionary:
	var lo: Vector2i = state["min"]
	var words: Array = []
	for p in state["words"]:
		words.append({"word": p["word"], "x": int(p["x"]) - lo.x, "y": int(p["y"]) - lo.y, "across": p["across"]})
	words.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["across"] != b["across"]:
			return a["across"]
		if a["y"] != b["y"]:
			return a["y"] < b["y"]
		return a["x"] < b["x"])
	var size: Vector2i = state["max"] - lo + Vector2i.ONE
	return {"w": size.x, "h": size.y, "words": words}


## The letters of a built corner by cell.
static func letters(corner: Dictionary) -> Dictionary:
	var out := {}
	for p in corner["words"]:
		var step := ACROSS if p["across"] else DOWN
		for i in String(p["word"]).length():
			out[Vector2i(p["x"], p["y"]) + step * i] = String(p["word"])[i]
	return out


## Every run of two or more letters in the grid, as "A:x,y:WORD" or "D:x,y:WORD". A fair
## corner has exactly the runs of its own words.
static func runs(corner: Dictionary) -> Array:
	var cells := letters(corner)
	var out: Array = []
	for cell in cells:
		for across in [true, false]:
			var step := ACROSS if across else DOWN
			if cells.has(cell - step) or not cells.has(cell + step):
				continue
			var text := ""
			var c: Vector2i = cell
			while cells.has(c):
				text += String(cells[c])
				c += step
			out.append("%s:%d,%d:%s" % ["A" if across else "D", cell.x, cell.y, text])
	out.sort()
	return out
