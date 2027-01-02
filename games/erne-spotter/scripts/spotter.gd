extends RefCounted
## Which words the next corner is made of, and how each one fared. Pure.
##
## A word's record: {"box": 0..4, "due": corner number, "seen": times met, "clean": times typed
## without help}. Spacing is counted in finished corners, not days, so nothing is lost by a week
## away and no clock can be missed. A word typed without help climbs a box and waits longer; a
## word that needed a peek or was typed wrong drops to box 0 and is back within two corners.

const TOP := 4
const WAIT := {1: 3, 2: 10, 3: 30, 4: 90}  # corners until a word in that box is due again
const AGAIN := 2  # ... and after a miss
const KNOWN := 3  # box from which a word counts as known
const CLEAN := "clean"
const MISSED := "missed"
const PASSED := "passed"  # the crossings filled it: neither way

const TARGET := 6  # words in a corner
const DUE_FIRST := 12  # reviews waiting above which new words slow down
const SLOW := 3  # ... to one new word in this many corners
const POOL := 26


static func level(records: Dictionary, word: String) -> int:
	return -1 if not records.has(word) else int(records[word]["box"])


static func due_words(records: Dictionary, corner: int) -> Array:
	var out: Array = records.keys().filter(func(w: String) -> bool: return int(records[w]["due"]) <= corner)
	out.sort_custom(func(a: String, b: String) -> bool:
		var ra: Dictionary = records[a]
		var rb: Dictionary = records[b]
		if ra["box"] != rb["box"]:
			return ra["box"] < rb["box"]
		if ra["due"] != rb["due"]:
			return ra["due"] < rb["due"]
		return a < b)
	return out


## The priority list for the next corner. Reviews come first, so words do not pile up unseen. A new
## word is offered second, so the list keeps growing (only every third corner while a dozen or more
## reviews wait): the weakest due word, a new word, the other due words, then as many new words as
## there is room for, then the met words that are due soonest, to give the grid something to cross.
static func pool(records: Dictionary, order: Array, corner: int) -> Array:
	var due := due_words(records, corner)
	var fresh: Array = []
	for w in order:
		if fresh.size() >= POOL:
			break
		if not records.has(w):
			fresh.append(w)
	var room := clampi(TARGET - due.size(), 1, TARGET)
	var out: Array = due.slice(0, 1)
	if due.size() < DUE_FIRST or corner % SLOW == 0:
		out.append_array(fresh.slice(0, 1))
	out.append_array(due.slice(1, DUE_FIRST))
	# With few reviews waiting there is room for several new words, and some spares to cross with.
	if due.size() < TARGET:
		out.append_array(fresh.slice(1, room + POOL - DUE_FIRST))
	for w in due.slice(DUE_FIRST):
		if out.size() >= POOL:
			break
		out.append(w)
	var later: Array = records.keys().filter(func(w: String) -> bool: return not out.has(w))
	later.sort_custom(func(a: String, b: String) -> bool:
		if records[a]["due"] != records[b]["due"]:
			return records[a]["due"] < records[b]["due"]
		return a < b)
	for w in later:
		if out.size() >= POOL:
			break
		out.append(w)
	for w in fresh:
		if out.size() >= POOL:
			break
		if not out.has(w):
			out.append(w)
	return out.slice(0, POOL)


## Files the result of one word after corner number `corner` (1 for the first). A word that came
## round before it was due (to give a grid something to cross) is not moved up: recalling it soon
## after the last time says little.
static func record(records: Dictionary, word: String, outcome: String, corner: int) -> void:
	var early: bool = records.has(word) and corner < int(records[word]["due"])
	var r: Dictionary = records.get(word, {"box": 0, "due": 0, "seen": 0, "clean": 0})
	r["seen"] = int(r["seen"]) + 1
	match outcome:
		CLEAN:
			r["clean"] = int(r["clean"]) + 1
			if early:
				records[word] = r
				return
			r["box"] = mini(int(r["box"]) + 1, TOP)
			r["due"] = corner + int(WAIT[r["box"]])
		MISSED:
			r["box"] = 0
			r["due"] = corner + AGAIN
		_:
			r["due"] = mini(int(r["due"]), corner + AGAIN + 1) if early else corner + AGAIN + 1
	records[word] = r


static func met(records: Dictionary) -> int:
	return records.size()


static func known(records: Dictionary) -> int:
	return records.values().filter(func(r: Dictionary) -> bool: return int(r["box"]) >= KNOWN).size()


## Words that have been typed without help at least once.
static func spotted(records: Dictionary) -> int:
	return records.values().filter(func(r: Dictionary) -> bool: return int(r["clean"]) > 0).size()
