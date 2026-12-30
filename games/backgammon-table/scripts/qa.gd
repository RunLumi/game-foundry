extends RefCounted
## QA hooks for Backgammon Table: deterministic games and screens for the tests, for
## tools/qa_shot.gd and for the store pictures. Everything goes through the game's own taps.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Record = preload("res://scripts/record.gd")

static var _played: Dictionary = {}

var g = null


func _init(host) -> void:
	g = host


## A fresh deterministic game, coach done, no waiting.
func reset(seed_no: int) -> void:
	g.instant = true
	g.scores = [0, 0]
	g.coach_step = g.COACH.size()
	g.start_game(seed_no)


## Plays n of your turns, the hint's first step each time.
func play_turns(n: int) -> void:
	var played := 0
	var guard := 0
	while played < n and guard < 400 and g.st["phase"] != "over":
		guard += 1
		if not g.my_turn() or g.legal_cache.is_empty():
			break
		var h := AI.hint(g.st)
		if h.is_empty():
			break
		var before := int(g.st["rolls"])
		g.tap_point(int(h["from"]))
		g.tap_point(int(h["to"]))
		if int(g.st["rolls"]) != before:
			played += 1


## Plays until someone wins, you using the hint at every step. Returns the number of turns.
func play_game(max_turns: int = 600) -> int:
	var turns := 0
	while g.st["phase"] != "over" and turns < max_turns:
		var before := R.key(g.st)
		play_turns(1)
		turns += 1
		if R.key(g.st) == before and g.my_turn():
			break
	return turns


## The same game played by somebody who often takes the first legal step instead of the hint,
## so the record has something to show.
func play_loosely(max_turns: int = 600) -> void:
	var guard := 0
	while g.st["phase"] != "over" and guard < max_turns * 4 and g.my_turn() and not g.legal_cache.is_empty():
		guard += 1
		var s: Dictionary = AI.hint(g.st) if guard % 3 != 0 else g.legal_cache[g.legal_cache.size() / 2]
		g.tap_point(int(s["from"]))
		if g.st["phase"] == "move" and g.sel_from >= 0:
			g.tap_point(int(s["to"]))


## "mid@ja" shows the mode "mid" in Japanese.
func mode(name: String) -> void:
	if name.contains("@"):
		g.set_language(name.get_slice("@", 1))
		g.relocalize()
		name = name.get_slice("@", 0)
	g.instant = true
	g.coach_step = g.COACH.size()
	match name:
		"launch":
			g.coach_step = 0
			g.start_game(1)
		"mid", "help":
			reset(11)
			play_turns(5)
			if g.my_turn():
				var h := AI.hint(g.st)
				if not h.is_empty():
					g.tap_point(int(h["from"]))
			if name == "help":
				g.hint()
				g.sheets.open_help()
		"menu":
			reset(5)
			g.sheets.open_menu()
		"hint":
			reset(11)
			play_turns(5)
			g.hint()
		"dice":
			reset(5)
			g.rolled = [[352, 341, 366, 338, 349, 360, 1053, 171], [347, 358, 336, 363, 344, 354, 1051, 178]]
			g.sheets.open_dice()
		"language":
			reset(5)
			g.sheets.open_language()
		"bear", "win", "gammon":
			reset(3)
			bear_off_table(name == "gammon")
			g.render()
			g.tap_point(2)
			if name != "bear":
				g.tap_point(0)
				if g.my_turn() and g.st["phase"] != "over":
					g.tap_point(1)
					g.tap_point(0)
		"lost", "won", "back", "swap", "swapped":
			if name == "swapped":
				_finished("swapped", 0)
			else:
				_finished("won" if name == "won" else "lost", 0 if name == "won" else 1)
			g.sheets.close_sheets()
			if name == "back":
				g.go_back()
			elif name == "swap":
				g.swap_sides()
			else:
				g.sheets.show_game_end()
	g.instant = DisplayServer.get_name() == "headless"
	g.render()


## A finished game for the result screens: played once, then remembered.
func _finished(what: String, winner: int) -> void:
	if not _played.has(what):
		if what == "swapped":
			_finished("lost", 1)
			g.level = 0
			g.swap_sides()
			play_game()
		else:
			g.level = 3 if winner == 1 else 0
			for n in range(1, 40):
				reset(n)
				play_loosely()
				if g.st["phase"] == "over" and int(g.st["winner"]) == winner and not (g.rec["worst"] as Dictionary).is_empty():
					break
		_played[what] = {"game": g.snapshot().duplicate(true), "scores": g.scores.duplicate()}
	else:
		g.token += 1
		g.busy = false
		g._restore(_played[what]["game"])
		g.scores = _played[what]["scores"].duplicate()
	g._legal_key = ""


## A bearing-off table: you have 13 off and checkers on points 2 and 1; the computer has 9 off
## (none with `shut_out`, which makes your win a gammon).
func bear_off_table(shut_out: bool = false) -> void:
	var me: Array = []
	me.resize(26)
	me.fill(0)
	me[0] = 13
	me[2] = 1
	me[1] = 1
	var opp: Array = []
	opp.resize(26)
	opp.fill(0)
	opp[0] = 0 if shut_out else 9
	opp[24] = 2
	opp[20] = 2
	opp[22] = 11 if shut_out else 2
	g.st = {"b": [me, opp], "turn": 0, "phase": "move", "dice": [2, 1], "left": [2, 1], "seed": 3, "rolls": 9,
		"winner": -1, "result": {}, "number": g.game_no}
	g.rec = {}
	g.undo_stack.clear()
	g._clear_marks()
	g._legal_key = ""
