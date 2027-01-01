extends RefCounted
## The rules: a room seen from above, the light that falls into it, and the mirrors in it. No drawing, no saving.
##
## A room is {"w", "h", "n", "rows", "sun", "answer"}: `n` mirrors to place; `rows` one letter for each square;
## `sun` the windows as [x, y, direction] of the first square the light enters; `answer` the only way to do it, as
## [x, y, kind] in the order in which the light meets the mirrors. The letters:
##   .  floor, the only place for a mirror       #  furniture, stops the light
##   C  the cat, wants light, stops it           F  flowers, want light, let it pass
##   B  the baby, must stay dark                 / \  a mirror that is nailed down
##   s z  glass, set like / and \: lets the light through and also turns it

const RIGHT := 0
const DOWN := 1
const LEFT := 2
const UP := 3
const STEP := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const SLASH := 1  # "/"
const BACK := 2  # "\"
const WANTS := ["C", "F"]
const MOST := 8  # squares on a side


## Where light going in `dir` goes after a mirror. Both sides reflect.
static func turned(dir: int, kind: int) -> int:
	return [UP, LEFT, DOWN, RIGHT][dir] if kind == SLASH else [DOWN, RIGHT, UP, LEFT][dir]


static func letter(room: Dictionary, at: Vector2i) -> String:
	if at.x < 0 or at.y < 0 or at.x >= room["w"] or at.y >= room["h"]:
		return ""
	return room["rows"][at.y][at.x]


static func is_floor(room: Dictionary, at: Vector2i) -> bool:
	return letter(room, at) == "."


static func squares(room: Dictionary, letters: Array) -> Array:
	var out: Array = []
	for y in room["h"]:
		for x in room["w"]:
			if room["rows"][y][x] in letters:
				out.append(Vector2i(x, y))
	return out


## Follows the light. `mirrors` is Vector2i -> kind. Returns "legs", each [square, direction in, how far it is from
## the window], and "lit", square -> true, for everything the light touches.
static func shine(room: Dictionary, mirrors: Dictionary) -> Dictionary:
	var legs: Array = []
	var lit := {}
	var seen := {}
	var todo: Array = []
	for s in room["sun"]:
		todo.append([Vector2i(s[0], s[1]), int(s[2]), 0])
	while not todo.is_empty():
		var leg: Array = todo.pop_front()
		var at: Vector2i = leg[0]
		var dir: int = leg[1]
		var what := letter(room, at)
		if what == "" or seen.has([at, dir]):
			continue
		seen[[at, dir]] = true
		legs.append(leg)
		lit[at] = true
		for next in ways_out(what, dir, int(mirrors.get(at, 0))):
			todo.append([at + STEP[next], next, leg[2] + 1])
	return {"legs": legs, "lit": lit}


## The directions in which light leaves a square: none, one, or two behind glass.
static func ways_out(what: String, dir: int, mirror: int) -> Array:
	match what:
		".":
			return [dir] if mirror == 0 else [turned(dir, mirror)]
		"F":
			return [dir]
		"/":
			return [turned(dir, SLASH)]
		"\\":
			return [turned(dir, BACK)]
		"s":
			return [dir, turned(dir, SLASH)]
		"z":
			return [dir, turned(dir, BACK)]
	return []  # furniture, the cat, the baby


## Everybody who wants light has some, and the baby has none.
static func is_done(room: Dictionary, mirrors: Dictionary) -> bool:
	if mirrors.size() > int(room["n"]):
		return false
	var lit: Dictionary = shine(room, mirrors)["lit"]
	return squares(room, WANTS).all(func(at: Vector2i) -> bool: return lit.has(at)) and not baby_lit(room, lit)


static func baby_lit(room: Dictionary, lit: Dictionary) -> bool:
	return squares(room, ["B"]).any(func(at: Vector2i) -> bool: return lit.has(at))


static func answer(room: Dictionary) -> Dictionary:
	var out := {}
	for m in room["answer"]:
		out[Vector2i(m[0], m[1])] = int(m[2])
	return out


## Only mirrors that may stand there, and not more than there are.
static func clean_mirrors(room: Dictionary, mirrors: Dictionary) -> Dictionary:
	var out := {}
	for at in mirrors:
		if out.size() < int(room["n"]) and is_floor(room, at) and int(mirrors[at]) in [SLASH, BACK]:
			out[at] = int(mirrors[at])
	return out


## What to do next, compared with the only answer. {"do": "take"|"turn"|"put", "at", "kind"}, {} when all is right.
## A mirror in a wrong square comes first, because it can hold up all that follows.
static func advice(room: Dictionary, mirrors: Dictionary) -> Dictionary:
	var right := answer(room)
	for at in mirrors:
		if not right.has(at):
			return {"do": "take", "at": at, "kind": 0}
	for at in right:
		if mirrors.has(at) and mirrors[at] != right[at]:
			return {"do": "turn", "at": at, "kind": right[at]}
	for at in right:
		if not mirrors.has(at):
			return {"do": "put", "at": at, "kind": right[at]}
	return {}


## Every way to do the room with at most its number of mirrors, each mirror in the light; stops at `limit`.
## Slow for many mirrors: tools/rooms/make_rooms.cpp does the same for all rooms when they are made.
static func solve(room: Dictionary, limit: int) -> Array:
	var found: Array = []
	_search(room, {}, {}, int(room["n"]), limit, found)
	return found


## `known`: squares where the search has decided, 0 for "stays empty".
static func _search(room: Dictionary, known: Dictionary, mirrors: Dictionary, left: int, limit: int, found: Array) -> void:
	if found.size() >= limit:
		return
	var way := shine(room, mirrors)
	for leg in way["legs"]:
		var at: Vector2i = leg[0]
		if letter(room, at) == "B" and not _open_before(way["legs"], known, room, left):
			return
		if left > 0 and is_floor(room, at) and not known.has(at):
			var next := known.duplicate()
			next[at] = 0
			_search(room, next, mirrors, left, limit, found)
			for kind in [SLASH, BACK]:
				next = known.duplicate()
				next[at] = kind
				var more := mirrors.duplicate()
				more[at] = kind
				_search(room, next, more, left - 1, limit, found)
			return
	if is_done(room, mirrors):
		found.append(mirrors)


static func _open_before(legs: Array, known: Dictionary, room: Dictionary, left: int) -> bool:
	return left > 0 and legs.any(func(leg: Array) -> bool: return is_floor(room, leg[0]) and not known.has(leg[0]))
