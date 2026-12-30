extends RefCounted
## What Maren scores with the dice of a finished solo game: the same dice for the same places,
## her own choices. Worked out on a thread, so the result card never stutters.

const R = preload("res://scripts/rules.gd")
const Ai = preload("res://scripts/ai.gd")
const Fate = preload("res://scripts/fate.gd")

var total := -1  # -1 until it is known
var _thread: Thread = null
var _asked := ""
var _found := {}  # totals of this session, so opening a result again costs nothing
var _old: Array[Thread] = []  # left to finish by themselves; nobody waits for them


func begin(seed_no: int, style: int, at_once: bool = false) -> void:
	stop()
	_asked = "%d|%d" % [seed_no, style]
	if _found.has(_asked):
		total = _found[_asked]
		return
	for s in [R.CLASSIC, R.NORDIC]:
		R.boxes(s)  # both lists exist before a second thread reads them
	if not at_once and OS.has_feature("threads"):
		_thread = Thread.new()
		if _thread.start(play.bind(seed_no, style)) == OK:
			return
		_thread = null
	total = play(seed_no, style)
	_found[_asked] = total


## True when the total is here or on its way.
func known() -> bool:
	return total >= 0 or _thread != null


## True once, when the answer has arrived.
func arrived() -> bool:
	for t in _old.duplicate():
		if not t.is_alive():
			t.wait_to_finish()
			_old.erase(t)
	if _thread == null or _thread.is_alive():
		return false
	total = int(_thread.wait_to_finish())
	_found[_asked] = total
	_thread = null
	return true


## Forgets the question. A running thread ends on its own, so a tap never waits for it.
func stop() -> void:
	total = -1
	if _thread != null:
		_old.append(_thread)
		_thread = null


## Before the game closes every thread must have ended.
func finish() -> void:
	stop()
	for t in _old:
		t.wait_to_finish()
	_old.clear()


static func play(seed_no: int, style: int) -> int:
	var card := {}
	var memo := {}  # her own: the game may use Maren's at the same time
	for turn in R.boxes(style).size():
		var dice := Fate.roll(seed_no, 0, turn, 0, [], 0)
		for used in [1, 2]:
			var keep := Ai.choose_hold(dice, 3 - used, card, style, Fate.choice_seed(seed_no, turn, used), memo)
			if keep == Ai.KEEP_ALL:
				break
			dice = Fate.roll(seed_no, 0, turn, used, dice, keep)
		card = R.commit(style, Ai.choose_box(dice, card, style), dice, card)
	return R.total(style, card)
