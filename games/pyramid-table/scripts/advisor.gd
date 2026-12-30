extends RefCounted
## Answers two questions about the table without freezing the screen:
##   can this position still be won, and with which moves?
##   if not, what is the latest position of this game that can?
## The search runs in slices, a few milliseconds a frame; how far it may go is counted in
## positions, so the answer does not depend on the speed of the phone.
##
## A position that can be won can also be won from every position before it, so the way back is
## found by halving the history. `lost` is a proof; without it a missing way is only "not found".

const Solver = preload("res://scripts/solver.gd")

const FIRST_SLICE := 200  # positions in the frame of the tap: enough for most answers
const SLICE := 60
const FRAME_USEC := 6000
const HERE_LIMIT := 24000  # positions for the table as it is
const BACK_LIMIT := 6000  # positions for one earlier place
const NONE := -2
const START := -1  # back_to: only the deal's first position is known to be winnable

signal answered

var busy := false
var found := false  # `line` wins from the position asked about
var lost := false  # proved: nothing wins from the position asked about
var first_lost := false  # proved: nothing wins from the oldest position there is
var line: Array = []  # winning moves from the position asked about, or from back_to
var back_to := NONE  # index in the history, START or NONE

var _solver := Solver.new()
var _history: Array = []
var _start_wins := false
var _low := 0
var _high := 0
var _at := 0
var _best: Array = []


func clear() -> void:
	busy = false
	found = false
	lost = false
	first_lost = false
	line = []
	back_to = NONE


## history: earlier positions as [{state, moves}], oldest first. start_wins: this deal is on the
## list of winnable deals.
func ask(now: Dictionary, history: Array, start_wins: bool, at_once: bool = false) -> void:
	clear()
	_history = history
	_start_wins = start_wins
	_low = -1
	_high = history.size()
	_at = _high
	_best = []
	busy = true
	_solver.begin(now)
	step(1 << 40 if at_once else FIRST_SLICE)


## A few milliseconds of work: call it once a frame while `busy`.
func work() -> void:
	var until := Time.get_ticks_usec() + FRAME_USEC
	while busy and Time.get_ticks_usec() < until:
		step(SLICE)


func step(budget: int) -> void:
	while busy and budget > 0:
		var here := _at == _history.size()
		var limit := HERE_LIMIT if here else BACK_LIMIT
		var result := _solver.search(mini(budget, maxi(limit - _solver.total, 1)))
		budget -= maxi(_solver.nodes, 1)
		if result == Solver.UNSURE and _solver.total < limit:
			continue
		if result == Solver.WON and here:
			found = true
			line = _solver.line()
			_finish()
			return
		if here:
			lost = result == Solver.LOST
		if _at == 0:
			first_lost = result == Solver.LOST
		if result == Solver.WON:
			_low = _at
			_best = _solver.line()
		else:
			_high = _at
		_next_back()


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
	_solver.begin(_history[_at]["state"])


func _finish() -> void:
	busy = false
	answered.emit()
