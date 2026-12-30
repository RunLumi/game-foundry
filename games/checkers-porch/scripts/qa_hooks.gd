extends RefCounted
## QA hooks for tools/qa_shot.gd, store capture and the tests. Static functions that take the
## main scene as `h`. Never reached by play.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const P = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")


static func reset(h, seed_value: int) -> void:
	h.rng.seed = seed_value
	h.next_opponent = 0
	h.next_two_player = false
	h.opponent = 0
	h.qa_hold = false
	h.new_game()
	h.coach_step = P.COACH.size()
	h.persist()
	h.render()


## Plays n plies through the game's own tap methods: the player's moves are chosen by
## the Walt-level computer, the neighbour's moves are played as it would play them.
static func play_moves(h, n: int) -> void:
	var held: bool = h.qa_hold
	h.qa_hold = true
	for k in n:
		if h.over:
			break
		if h.to_move == R.LIGHT:
			h._ai_reply()
		else:
			var pick: Dictionary = AI.choose(h.board, R.DARK, h.jumps_required, 1, h.rng)
			_select_move(h, pick["move"])
	h.qa_hold = held
	h.render()


## Two-player plies through the taps: whoever is to move gets the Walt-level choice.
static func play_two(h, n: int) -> void:
	var held: bool = h.qa_hold
	h.qa_hold = true
	for k in n:
		if h.over:
			break
		var pick: Dictionary = AI.choose(h.board, h.to_move, h.jumps_required, 1, h.rng)
		_select_move(h, pick["move"])
	h.qa_hold = held
	h.render()


static func _select_move(h, mv: Dictionary) -> void:
	var path: Array = mv["path"]
	h.tap_square(path[0])
	for k in range(1, path.size()):
		if h.selected < 0:
			break
		h.tap_square(path[k])


static func stage(h, pieces: Dictionary, side: int) -> void:
	h.taken_marks = []
	var vals: Array = []
	vals.resize(32)
	vals.fill(0)
	for k in pieces:
		vals[k] = pieces[k]
	h.board = vals
	h.to_move = side
	h.history = Save.fresh_history(h.board, side)
	h.over = false
	h.result = ""
	h.ai_wait = false
	h.ai_token += 1
	h.last_path = []
	h.hint_path = []
	h.note = ""
	h._clear_selection()
	h.render()


static var _lost: Dictionary = {}  # one lost game and its look back, worked out once


## A game lost to June's stronger neighbour Hank, shown with its result card.
static func lose(h) -> void:
	if _lost.is_empty():
		var g := RandomNumberGenerator.new()
		g.seed = 12
		while _lost.is_empty():
			h.new_game()
			h.opponent = 5
			h.qa_hold = true
			while not h.over:
				var level := 0 if h.to_move == R.DARK else 1
				h._play(AI.choose(h.board, h.to_move, true, level, g, h.history)["move"], h.to_move == R.DARK)
			if h.result == "loss" and not h.found.is_empty():
				_lost = {"history": h.history, "found": h.found}
	h.new_game()
	h.opponent = 5
	h.history = _lost["history"]
	h._take_position()
	h.over = true
	h.result = "loss"
	h.lost_run = 2
	h.render()
	h.sheets.show_result({"res": "loss", "moves": h.moves_made, "kings": h.kings_made, "level": 5, "fresh": [],
		"next": 0, "why": "", "practice": false})
	h.found = _lost["found"]
	h.sheets.show_look_back(h.found)


## Screenshot and test states. Modes: mid, menu, win, crown, jump, risk, two, two_win, help, loss, back, draw, languages.
static func mode(h, which: String) -> void:
	var threaded: bool = h.thinker.threaded
	h.thinker.threaded = false  # staged states are ready when this returns
	_stage_mode(h, which)
	h.thinker.threaded = threaded


static func _stage_mode(h, mode: String) -> void:
	match mode:
		"loss":
			reset(h, 3)
			lose(h)
		"back":
			reset(h, 3)
			lose(h)
			h.go_back()
		"draw":
			reset(h, 3)
			play_moves(h, 6)
			h.over = true
			h.result = "draw"
			h.render()
			h.sheets.show_result({"res": "draw", "moves": 60, "kings": 2, "level": 2, "fresh": ["first_win"], "next": -1, "why": "repeat", "practice": true})
		"languages":
			reset(h, 9)
			h.sheets.open_languages()
		"help":
			reset(h, 3)
			play_moves(h, 4)
			h.hint()
			h.open_help()
		"two":
			reset(h, 21)
			h.next_two_player = true
			h.new_game()
			h.coach_step = P.COACH.size()
			h.persist()
			play_two(h, 5)
		"two_win":
			reset(h, 23)
			h.next_two_player = true
			h.new_game()
			h.coach_step = P.COACH.size()
			# Light's man on 18 jumps Dark's last piece on 22 and lands on 25.
			stage(h, {18: -1, 22: 1}, R.LIGHT)
			h.tap_square(18)
			h.tap_square(25)
		"mid":
			reset(h, 3)
			play_moves(h, 6)
		"menu":
			reset(h, 9)
			play_moves(h, 4)
			h.sheets.open_menu(false)
		"win":
			reset(h, 7)
			stage(h, {21: 1, 25: 1, 31: 2, 17: -1}, R.DARK)
			h.moves_made = 30
			h.kings_made = 2
			h.taken_by_you = 10
			h.taken_by_them = 9
			h.tap_square(21)
			h.tap_square(14)
		"crown":
			reset(h, 5)
			h.qa_hold = true
			stage(h, {4: 1, 22: -1, 27: 1}, R.DARK)
			h.tap_square(4)
			h.tap_square(0)
		"risk":
			reset(h, 13)
			h.qa_hold = true
			h.show_risk = true
			stage(h, {17: -1, 21: -1, 22: 1, 29: 1, 31: 1, 5: -1, 1: -1, 25: 1, 20: 1, 14: -1}, R.LIGHT)
			for m in R.legal_moves(h.board, R.LIGHT, h.jumps_required):
				if m["path"] == [17, 26]:
					h._play(m, false)
		"jump":
			reset(h, 11)
			h.qa_hold = true
			stage(h, {21: 1, 17: -1, 31: 1, 26: 0}, R.DARK)
			h.tap_square(31)
