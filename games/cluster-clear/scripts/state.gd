extends RefCounted
## What the player is doing and what they have done, and the file it is kept in.
##
## One tray is in play at a time: a numbered one or the tray of a day. It is saved after every
## tap, so closing the game loses nothing. Take back goes all the way to the start of the tray.

const Rules = preload("res://scripts/rules.gd")
const Levels = preload("res://scripts/levels.gd")
const Solver = preload("res://scripts/solver.gd")

const PATH := "user://cluster_clear.json"
const DAYS_KEPT := 60
## Half-done trays kept besides the one in play; the oldest goes first.
const PARKED_KEPT := 12
## How long "Show a way" may search before it says it does not know.
const SEARCH_MS := 900

var path := PATH

var mode := "shore"          # "shore" or "day"
var number := 1              # the numbered tray in play (or last played)
var day := ""                # the date of the day tray in play
var start: Array = []        # the tray as dealt
var way: Array = []          # one way to empty it: taps in order, Vector2i
var board: Array = []        # the tray now
var history: Array = []      # [[board before a tap, score before it], ...]
var score := 0

var best := {}               # "n12" or "d2027-01-02" -> best score
var cleared := {}            # the same keys -> true once emptied
var finished := 0            # trays played to the end, for the review request
var coach_done := false
var two_taps := true
var reduce_motion := false
var lang := ""
## Trays left half done, so that looking at another one loses nothing.
var parked := {}             # tray key -> {"mode", "day", "start", "way", "board", "history", "score", "ended"}
## How this deal has already been counted: "", "fail" or "win". Taking back the last tap and
## ending again counts nothing twice.
var ended := ""


# --- the tray in play ------------------------------------------------------------------------

func key() -> String:
	return "d" + day if mode == "day" else "n%d" % number


func open_number(n: int) -> bool:
	n = clampi(n, 1, Levels.COUNT)
	if mode == "shore" and number == n and has_tray() and not over():
		return true
	_park()
	if _unpark("n%d" % n):
		number = n
		return true
	var made := Levels.build(n)
	if made.is_empty():
		return false
	mode = "shore"
	number = n
	day = ""
	_deal(made)
	return true


func open_day(date_text: String) -> bool:
	if mode == "day" and day == date_text and has_tray():
		return true
	_park()
	if _unpark("d" + date_text):
		return true
	var made := Levels.build_day(date_text)
	if made.is_empty():
		return false
	mode = "day"
	day = date_text
	_deal(made)
	return true


func _park() -> void:
	if not has_tray() or history.is_empty() or over():
		return
	parked.erase(key())
	parked[key()] = {"mode": mode, "day": day, "number": number, "start": start, "way": _pairs(way), "board": board,
		"history": history, "score": score, "ended": ended}
	while parked.size() > PARKED_KEPT:
		parked.erase(parked.keys()[0])


func _unpark(id: String) -> bool:
	var kept: Variant = parked.get(id)
	if not kept is Dictionary:
		return false
	parked.erase(id)
	_load_tray((kept as Dictionary).duplicate(true))
	return has_tray() and key() == id


static func _pairs(cells: Array) -> Array:
	var out: Array = []
	for cell in cells:
		out.append([cell.x, cell.y])
	return out


func _deal(made: Dictionary) -> void:
	start = Rules.copy(made["board"])
	board = Rules.copy(made["board"])
	way = (made["way"] as Array).duplicate()
	history = []
	score = 0
	ended = ""


## Deals the same tray again. It is a step like any other, so Take back undoes it.
func restart() -> void:
	if history.is_empty() or Rules.equal(board, start):
		return
	history.append([Rules.copy(board), score])
	board = Rules.copy(start)
	score = 0
	ended = ""


func has_tray() -> bool:
	return not start.is_empty()


## Nothing left to tap: the tray is empty or every piece left stands alone among other kinds.
func over() -> bool:
	return has_tray() and not Rules.has_group(board)


func emptied() -> bool:
	return has_tray() and board.is_empty()


func group_at(cell: Vector2i) -> Array[Vector2i]:
	return Rules.group_at(board, cell)


## Takes the group at `cell`. Returns {} when there is no group there, otherwise
## {"cells", "kind", "points", "bonus", "over", "emptied"}.
func collect(cell: Vector2i) -> Dictionary:
	var cells := Rules.group_at(board, cell)
	if cells.size() < 2:
		return {}
	var kind := Rules.kind_at(board, cell)
	history.append([Rules.copy(board), score])
	board = Rules.take(board, cells)
	var gained := Rules.points(cells.size())
	var bonus := Rules.CLEAR_BONUS if board.is_empty() else 0
	score += gained + bonus
	var done := over()
	var news := done and _record()
	return {"cells": cells, "kind": kind, "points": gained, "bonus": bonus, "over": done, "emptied": board.is_empty(),
		"news": news}


func can_take_back() -> bool:
	return not history.is_empty()


func take_back() -> bool:
	if history.is_empty():
		return false
	var step: Array = history.pop_back()
	board = step[0]
	score = int(step[1])
	return true


## Keeps the record of a tray that has ended. True when this is news: the first end of this
## deal, or the first time it is emptied.
func _record() -> bool:
	var k := key()
	var result := "win" if board.is_empty() else "fail"
	var news := ended == "" or (ended == "fail" and result == "win")
	if ended == "":
		finished += 1
	if news:
		ended = result
	best[k] = maxi(int(best.get(k, 0)), score)
	if board.is_empty():
		cleared[k] = true
	_drop_old_days()
	return news


func _drop_old_days() -> void:
	var days: Array = best.keys().filter(func(k: String) -> bool: return k.begins_with("d"))
	days.sort()
	while days.size() > DAYS_KEPT:
		var old: String = days.pop_front()
		best.erase(old)
		cleared.erase(old)


func cleared_count() -> int:
	return cleared.keys().filter(func(k: String) -> bool: return k.begins_with("n")).size()


func cleared_on_shore(shore: int) -> int:
	var n := 0
	for i in Levels.PER_SHORE:
		if cleared.has("n%d" % (shore * Levels.PER_SHORE + i + 1)):
			n += 1
	return n


## The first numbered tray not yet emptied, from the one last played onwards.
func next_open_number() -> int:
	for step in Levels.COUNT:
		var n := posmod(number - 1 + step, Levels.COUNT) + 1
		if not cleared.has("n%d" % n):
			return n
	return posmod(number, Levels.COUNT) + 1


# --- the way ---------------------------------------------------------------------------------

## How many taps of the known way lead to `tray`, or -1 when it is not on that way.
func way_step(tray: Array) -> int:
	var at := Rules.copy(start)
	for i in way.size() + 1:
		if Rules.equal(at, tray):
			return i
		if i == way.size():
			break
		at = Rules.take(at, Rules.group_at(at, way[i]))
	return -1


## How many taps must be taken back to stand on the known way again (the start always is).
func taps_back_to_way() -> int:
	if way_step(board) >= 0:
		return 0
	for back in range(1, history.size() + 1):
		if way_step(history[history.size() - back][0]) >= 0:
			return back
	return history.size()


## The next tap towards an empty tray.
## {"answer": Solver.YES|NO|UNKNOWN, "cell": Vector2i (only with YES), "known": bool}
func show_way(millis: int = SEARCH_MS) -> Dictionary:
	if board.is_empty():
		return {"answer": Solver.NO, "cell": Vector2i(-1, -1), "known": false}
	var step := way_step(board)
	if step >= 0 and step < way.size():
		return {"answer": Solver.YES, "cell": way[step], "known": true}
	var found := Solver.search(board, Solver.LIMIT, millis)
	var cell := Vector2i(-1, -1)
	if found["answer"] == Solver.YES and not (found["way"] as Array).is_empty():
		cell = found["way"][0]
	return {"answer": found["answer"], "cell": cell, "known": false}


# --- the file --------------------------------------------------------------------------------

func to_data() -> Dictionary:
	return {
		"v": 1, "mode": mode, "number": number, "day": day, "start": start, "way": _pairs(way), "parked": parked,
		"board": board, "history": history, "score": score, "best": best, "cleared": cleared,
		"finished": finished, "coach_done": coach_done, "two_taps": two_taps, "ended": ended,
		"reduce_motion": reduce_motion, "lang": lang,
	}


func save() -> bool:
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		push_warning("Cluster Clear could not save: %s" % FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify(to_data()))
	file.close()
	return DirAccess.rename_absolute(temporary, path) == OK


## Reads the file. A missing or damaged file leaves the defaults; a damaged tray is dropped
## while the records are kept.
func load_file() -> bool:
	if not FileAccess.file_exists(path):
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return false
	var data: Dictionary = json.data
	var flags := {"coach_done": coach_done, "two_taps": two_taps, "reduce_motion": reduce_motion}
	for name in flags:
		if data.get(name) is bool:
			set(name, data[name])
	if data.get("lang") is String:
		lang = data["lang"]
	if _is_number(data.get("finished")):
		finished = maxi(0, int(data["finished"]))
	if _is_number(data.get("number")):
		number = clampi(int(data["number"]), 1, Levels.COUNT)
	best = {}
	if data.get("best") is Dictionary:
		for k in data["best"]:
			if _is_number(data["best"][k]):
				best[String(k)] = int(data["best"][k])
	cleared = {}
	if data.get("cleared") is Dictionary:
		for k in data["cleared"]:
			cleared[String(k)] = true
	parked = {}
	if data.get("parked") is Dictionary:
		for id in data["parked"]:
			if data["parked"][id] is Dictionary and parked.size() < PARKED_KEPT:
				parked[String(id)] = data["parked"][id]
	_load_tray(data)
	return true


func _load_tray(data: Dictionary) -> void:
	start = []
	board = []
	way = []
	history = []
	score = 0
	ended = ""
	if data.get("mode") not in ["shore", "day"] or not data.get("day") is String:
		return
	var dealt: Variant = data.get("start")
	var now: Variant = data.get("board")
	if not Rules.is_tray(dealt, 7, 9) or (dealt as Array).is_empty() or not Rules.is_tray(now, 7, 9):
		return
	var taps: Array = []
	if not data.get("way") is Array:
		return
	for pair in data["way"]:
		if not pair is Array or (pair as Array).size() != 2 or not _is_number(pair[0]) or not _is_number(pair[1]):
			return
		taps.append(Vector2i(int(pair[0]), int(pair[1])))
	mode = data["mode"]
	day = data["day"]
	start = _ints(dealt)
	board = _ints(now)
	way = taps
	score = maxi(0, int(data["score"])) if _is_number(data.get("score")) else 0
	if data.get("ended") in ["fail", "win"]:
		ended = data["ended"]
	if mode == "shore" and _is_number(data.get("number")):
		number = clampi(int(data["number"]), 1, Levels.COUNT)
	if data.get("history") is Array:
		for step in data["history"]:
			if not step is Array or (step as Array).size() != 2 or not Rules.is_tray(step[0], 7, 9) or not _is_number(step[1]):
				history = []
				return
			history.append([_ints(step[0]), int(step[1])])


static func _is_number(value: Variant) -> bool:
	return value is int or value is float


static func _ints(tray: Variant) -> Array:
	var out: Array = []
	for column in tray:
		var made: Array = []
		for kind in column:
			made.append(int(kind))
		out.append(made)
	return out
