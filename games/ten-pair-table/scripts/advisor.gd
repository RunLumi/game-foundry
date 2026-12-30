extends RefCounted
## Finds a way to clear the board: quick trial games from a position, in small slices so a
## frame never waits. The first trial takes the pair nearest the top, the second the pair
## nearest the bottom, the rest seeded random pairs; a trial adds rows only when no pair is
## left. The first trial that clears the board is a proven line, and its first move is the
## hint. When no trial does, the same search walks back through the moves played to the
## latest position that can be cleared. A failed search proves nothing: callers may say
## "no way found", never "impossible". Same position, same answer.

const R = preload("res://scripts/rules.gd")

signal answered

const TRIES := 60  ## trial games from the position asked about
const BACK_TRIES := 8  ## trial games from each earlier position
const SLICE_US := 8000  ## work per frame

var busy := false
var found := false  ## a way to clear the asked position is known
var line: Array = []  ## its moves, in the format of the saved move list
var back_to := -1  ## how many moves of the game to keep when going back; -1 = nowhere known
var back_line: Array = []  ## the way to clear the board from there

var _number := 1
var _moves: Array = []
var _keep := 0
var _past: Array = []  # the positions after 0, 1, 2 ... moves, made when the search first walks back
var _try := 0
var _tries := TRIES
var _start: Dictionary = {}
var _cells: Array = []
var _adds := 0
var _spare := false
var _played: Array = []
var _rng := RandomNumberGenerator.new()


func clear() -> void:
	busy = false
	found = false
	line = []
	back_to = -1
	back_line = []


## Starts a search for `st`. With `at_once` it runs to the end before returning.
func ask(st: Dictionary, at_once: bool = false) -> void:
	clear()
	_number = int(st["number"])
	_moves = (st["moves"] as Array).duplicate(true)
	_keep = _moves.size()
	_past = []
	_open(st, TRIES)
	busy = true
	if at_once:
		while busy:
			work(1000000)


## One slice of the search. Call it every frame while busy.
func work(budget_us: int = SLICE_US) -> void:
	var until := Time.get_ticks_usec() + budget_us
	while busy and Time.get_ticks_usec() < until:
		_step()


func _open(st: Dictionary, tries: int) -> void:
	_start = st
	_tries = tries
	_try = 0
	_deal_trial()


func _deal_trial() -> void:
	_cells = (_start["cells"] as Array).duplicate()
	_adds = R.adds_left(_start)
	_spare = not _start["spare"]
	_played = []
	_rng.seed = 7919 * (_try + 1) + _number


## Plays one move of the current trial game.
func _step() -> void:
	if _cells.is_empty():
		_cleared()
		return
	var pairs := R.legal_pairs(_cells)
	if pairs.is_empty():
		if _adds > 0:
			_adds -= 1
			_played.append([R.ADD, R.ADD])
		elif _spare:
			_spare = false
			_played.append([R.SPARE, R.SPARE])
		else:
			_next_trial()
			return
		for v in _cells.duplicate():
			if v != 0:
				_cells.append(v)
		return
	var p: Array = pairs[0]
	if _try == 1:
		p = pairs[pairs.size() - 1]
	elif _try > 1:
		p = pairs[_rng.randi_range(0, pairs.size() - 1)]
	_cells[p[0]] = 0
	_cells[p[1]] = 0
	_cells = R.collapse(_cells)
	_played.append(p)


func _cleared() -> void:
	if _keep == _moves.size():
		found = true
		line = _played
	else:
		back_to = _keep
		back_line = _played
	_finish()


func _next_trial() -> void:
	_try += 1
	if _try < _tries:
		_deal_trial()
	elif _keep > 0:
		_keep -= 1
		if _past.is_empty():
			_past = positions(_number, _moves)
		_open(_past[_keep], BACK_TRIES)
	else:
		_finish()


## Every position of a game, from the deal on. The moves were legal when they were played.
static func positions(number: int, moves: Array) -> Array:
	var cells: Array = R.deal(number)["cells"]
	var adds := 0
	var spare := false
	var out: Array = [{"cells": cells, "adds": 0, "spare": false}]
	for m in moves:
		cells = cells.duplicate()
		if m[0] < 0:
			adds += 1 if adds < R.ADDS_MAX else 0
			spare = spare or int(m[0]) == R.SPARE
			cells.append_array(cells.filter(func(v: int) -> bool: return v != 0))
		else:
			cells[m[0]] = 0
			cells[m[1]] = 0
			cells = R.collapse(cells)
		out.append({"cells": cells, "adds": adds, "spare": spare})
	return out


func _finish() -> void:
	busy = false
	answered.emit()
