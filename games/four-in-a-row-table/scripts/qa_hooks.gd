extends RefCounted
## Staged boards for tests, tools/qa_shot.gd and the store pictures. `h` is the scene.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const COACH_DONE := 3
const QA_PUZZLE := 70
const QA_PUZZLE_WRONG := 0


## A fresh deterministic game against the computer, coach done, you to move.
static func reset(h, seed_no: int) -> void:
	h.instant = true
	h.mode = "cpu"
	h.scores = [0, 0]
	h.coach_step = COACH_DONE
	h.start_game(seed_no if seed_no % 2 == 1 else seed_no + 1)
	h.board.sync(h.st, false)
	h.board.show_line(false)
	h.render()


## Plays n of your moves through the game's own methods (the hint's column each time).
static func play_moves(h, n: int) -> void:
	for _i in n:
		if not h.my_turn() or h.st["over"]:
			break
		h.tap_column(h._advice()["col"])


static func mode(h, m: String) -> void:
	h.instant = true
	h.coach_step = COACH_DONE
	match m:
		"launch":
			h.start_game(1)
			h.coach_step = 0
		"mid", "help":
			reset(h, 7)
			_moves(h, [3, 3, 2, 4, 3, 2, 4, 4])
			h.hint()
			if m == "help":
				h.sheets.open_help()
		"win":
			reset(h, 3)
			_moves(h, [3, 2, 3, 2, 3, 1, 3])
		"helpkey":
			mode(h, "help")
			(func() -> void:
				for sc in h.sheet_layer.find_children("*", "ScrollContainer", true, false):
					(sc as ScrollContainer).scroll_vertical = 100000).call_deferred()
		"board_win":
			mode(h, "win")
			h.sheets.close_sheets.call_deferred()
		"draw":
			reset(h, 1)
			_moves(h, [6, 3, 5, 2, 2, 5, 5, 2, 6, 3, 6, 2, 4, 6, 3, 0, 5, 5, 3, 4, 6, 6, 2, 5, 2, 4, 0, 4, 1, 3, 1, 0, 4, 1, 1, 1, 0, 1, 0, 3, 4, 0])
		"puzzle", "puzzle_wrong", "puzzle_done":
			reset(h, 5)
			h.desk.open(QA_PUZZLE)
			if m == "puzzle_wrong":
				h.tap_column(QA_PUZZLE_WRONG)
			elif m == "puzzle_done":
				play_moves(h, 4)
		"puzzles":
			reset(h, 5)
			for i in range(1, 24):
				h.desk.solved[i] = true
			h.desk.n = 24
			h.sheets.more.open_puzzles()
		"two":
			reset(h, 7)
			h.names = ["Rosa", "Walter"]
			h.set_opponent("two", 0)
			for c in [3, 3, 2, 4, 3, 2, 4, 4, 1]:
				h.tap_column(c)
		"players":
			mode(h, "two")
			h.sheets.more.open_players()
		"menu":
			reset(h, 5)
			h.sheets.open_menu()
	h.instant = DisplayServer.get_name() == "headless"
	h.board.sync(h.st, false)
	h.board.show_line(false)
	h.render()


## Plays both sides' columns in order, the computer's replies skipped (qa only).
static func _moves(h, cols: Array) -> void:
	h.mode = "cpu"
	for c in cols:
		if h.st["over"]:
			break
		h.marks.append((h.st["moves"] as Array).size())
		h.st = R.drop(h.st, c)
	h.preview_col = cols.back()
	h.board.marker_col = h.preview_col
	if h.st["over"]:
		h._end_game()
