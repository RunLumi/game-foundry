extends RefCounted
## Answers two questions about the table without freezing the screen:
##   is there a way to win from here, and what is its first move?
##   if none is found, what is a late position in this game that can still be won?
## A search that needs longer runs in slices, one per frame.
##
## A position that can be won can also be won from every position before it, so the way back is
## found by halving the history. A win that is not found is not proof that there is none, so
## the texts say "found"; the place Go back leads to always has a winning line in hand.

const Solver = preload("res://scripts/solver.gd")

const FIRST_SLICE := 300  # positions in the frame of the tap: enough for most answers
const SLICE := 250
const BACK_LIMIT := 2500  # positions in one try from an earlier place
const NONE := -2
const START := -1  # back_to: only the deal's first position is known to be winnable

signal answered

var busy := false
var found := false  # a way to win from the position asked about; `line` holds it
var line: Array = []  # the winning moves from the position asked about, or from back_to
var back_to := NONE  # index in the history, START or NONE

var _solver := Solver.new()
var _explicit := false  # the table does not send safe cards home, so the line spells it out
var _history: Array = []
var _start_wins := false
var _low := 0
var _high := 0
var _at := 0
var _try := 0  # which of the solver's prices is being tried
var _best: Array = []
var _position: Dictionary = {}


func clear() -> void:
	busy = false
	found = false
	line = []
	back_to = NONE


## history: earlier positions as [{state, moves}], oldest first. start_wins: the deal itself is
## known to be winnable. dead: no move is left, so only the way back is wanted.
func ask(now: Dictionary, history: Array, start_wins: bool, settled: bool, dead: bool, at_once: bool) -> void:
	clear()
	_explicit = not settled
	_history = history
	_start_wins = start_wins
	_low = -1
	_high = history.size()
	_at = _high
	_best = []
	busy = true
	if dead:
		_next_back()
	else:
		_open(now)
	if busy:
		step(1 << 40 if at_once else FIRST_SLICE)


## One slice of work. Emits `answered` when the search ends.
func step(budget: int = SLICE) -> void:
	while busy and budget > 0:
		var here := _at == _history.size()
		var limit := Solver.TRY_LIMIT if here else BACK_LIMIT
		var result := _solver.search(mini(budget, maxi(limit - _solver.total, 1)))
		budget -= maxi(_solver.nodes, 1)
		if result == Solver.WON:
			if here:
				found = true
				line = _solver.line(_explicit)
				_finish()
				return
			_low = _at
			_best = _solver.line(_explicit)
			_next_back()
		elif result == Solver.UNSURE and _solver.total < limit:
			pass  # this try goes on in the next slice
		elif result == Solver.UNSURE and _try + 1 < Solver.CELL_COSTS.size():
			_try += 1
			_solver.begin(_position, Solver.CELL_COSTS[_try])
		else:
			_high = _at
			_next_back()


func _open(position: Dictionary) -> void:
	_position = position
	_try = 0
	_solver.begin(position, Solver.CELL_COSTS[0])


func _next_back() -> void:
	if _high - _low <= 1:
		if _low >= 0:
			back_to = _low
			line = _best
		elif _start_wins:
			back_to = START
		_finish()
		return
	_at = (_low + _high) / 2
	_open(_history[_at]["state"])


func _finish() -> void:
	busy = false
	answered.emit()
