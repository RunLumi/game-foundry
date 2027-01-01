extends RefCounted
## The rules of a fill-in and the reasons behind a hint. Pure functions; a paper is a Dictionary made by papers.gd:
## n, grid (the answer, "#" is black), slots (cells of every place, across first), words, answer (word of each slot),
## start (the slot printed beforehand, or -1), given (cells with a printed letter). `placed` holds for each slot the
## index of its word, or -1.

const MIN_WORD := 3


static func make(id: String, n: int, grid: String, words: Array, start: int, given: Array) -> Dictionary:
	var slots := slots_of(grid, n)
	var answer: Array = []
	for s in slots:
		answer.append(words.find(read_slot(grid, s)))
	return {"id": id, "n": n, "grid": grid, "slots": slots, "words": words, "answer": answer, "start": start, "given": given}


## Every run of three or more open squares, rows from the top, then columns from the left.
static func slots_of(grid: String, n: int) -> Array:
	var out: Array = []
	for dir in 2:
		for a in n:
			var run: Array = []
			for b in n + 1:
				var p := (a * n + b if dir == 0 else b * n + a) if b < n else -1
				if p >= 0 and grid[p] != "#":
					run.append(p)
					continue
				if run.size() >= MIN_WORD:
					out.append(run)
				run = []
	return out


static func read_slot(grid: String, slot: Array) -> String:
	var w := ""
	for p in slot:
		w += grid[p]
	return w


static func is_across(slot: Array) -> bool:
	return slot[1] - slot[0] == 1


static func blank(p: Dictionary) -> Array:
	var a: Array = []
	a.resize(p["slots"].size())
	a.fill(-1)
	if p["start"] >= 0:
		a[p["start"]] = p["answer"][p["start"]]
	return a


## The letters on the page, "" where a square is still empty. Empty when the words contradict each other.
static func letters(p: Dictionary, placed: Array) -> Array:
	var out: Array = []
	out.resize(p["grid"].length())
	out.fill("")
	for c in p["given"]:
		out[c] = p["grid"][c]
	if placed.size() != p["slots"].size():
		return []
	var used := {}
	for i in placed.size():
		var w: int = placed[i]
		if w < 0:
			continue
		if w >= p["words"].size() or used.has(w) or p["words"][w].length() != p["slots"][i].size():
			return []
		used[w] = true
		for k in p["slots"][i].size():
			var c: int = p["slots"][i][k]
			var ch: String = p["words"][w][k]
			if out[c] != "" and out[c] != ch:
				return []
			out[c] = ch
	return out


static func complete(p: Dictionary, placed: Array) -> bool:
	return not -1 in placed and not letters(p, placed).is_empty()


## The letters a word for this slot has to agree with: those of other words and the printed ones, not its own.
static func around(p: Dictionary, placed: Array, slot: int) -> Array:
	var a := placed.duplicate()
	a[slot] = -1
	var all := letters(p, a)
	return p["slots"][slot].map(func(c: int) -> String: return all[c])


static func agrees(word: String, pattern: Array) -> bool:
	if word.length() != pattern.size():
		return false
	for k in pattern.size():
		if pattern[k] != "" and pattern[k] != word[k]:
			return false
	return true


## Unused words that agree with what stands around the slot.
static func fits(p: Dictionary, placed: Array, slot: int) -> Array:
	var pattern := around(p, placed, slot)
	return range(p["words"].size()).filter(func(w: int) -> bool:
		return (not w in placed or placed[slot] == w) and agrees(p["words"][w], pattern))


## Slots that cross this one: [slot, place of the shared letter in this one, place in the other].
static func crossings(p: Dictionary, slot: int) -> Array:
	var out: Array = []
	for j in p["slots"].size():
		if j == slot or is_across(p["slots"][j]) == is_across(p["slots"][slot]):
			continue
		for k in p["slots"][slot].size():
			var t: int = p["slots"][j].find(p["slots"][slot][k])
			if t >= 0:
				out.append([j, k, t])
	return out


## The next step that can be explained. kind:
##   done; wrong (the word in `slot` fits but is not the one of the answer);
##   only_word (the slot takes one word); only_place (the word has one place);
##   ahead (every other word leaves a crossing slot without a word); look (none of these: `words` still fit).
## A step at `near` comes first.
static func advice(p: Dictionary, placed: Array, near: int = -1) -> Dictionary:
	if complete(p, placed):
		return {"kind": "done"}
	for i in placed.size():
		if placed[i] >= 0 and placed[i] != p["answer"][i]:
			return {"kind": "wrong", "slot": i, "word": placed[i]}
	var open: Array = range(placed.size()).filter(func(i: int) -> bool: return placed[i] < 0)
	if near in open:
		open.erase(near)
		open.push_front(near)
	var fit := {}
	for i in open:
		fit[i] = fits(p, placed, i)
	for i in open:
		if fit[i].size() == 1:
			return {"kind": "only_word", "slot": i, "word": fit[i][0]}
	for i in open:
		for w in fit[i]:
			if open.all(func(j: int) -> bool: return j == i or not w in fit[j]):
				return {"kind": "only_place", "slot": i, "word": w}
	for i in open:
		var left: Array = fit[i].filter(func(w: int) -> bool: return leaves_room(p, fit, i, w))
		if left.size() == 1:
			return {"kind": "ahead", "slot": i, "word": left[0]}
	var best: int = open[0]
	for i in open:
		if fit[i].size() < fit[best].size():
			best = i
	return {"kind": "look", "slot": best, "word": p["answer"][best], "words": fit[best]}


## Would every open crossing slot still have a word if `w` stood in `slot`?
static func leaves_room(p: Dictionary, fit: Dictionary, slot: int, w: int) -> bool:
	for x in crossings(p, slot):
		if not fit.has(x[0]):
			continue
		var ch: String = p["words"][w][x[1]]
		if not fit[x[0]].any(func(v: int) -> bool: return v != w and p["words"][v][x[2]] == ch):
			return false
	return true
