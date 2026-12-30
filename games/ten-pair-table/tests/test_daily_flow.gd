extends SceneTree
## The board of the day through the real scene, with the day fixed by today_override: the
## numbered board put aside comes back exactly; an unfinished daily resumes on its day, also after a
## relaunch; a cleared board counts once; damaged saved values load into a playable board.
const R = preload("res://scripts/rules.gd")
const Daily = preload("res://scripts/daily.gd")
const SAVE := "user://ten_pair_v1.json"
const T := 40  # today's day index in these tests
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(100.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: daily flow watchdog")
		_clean()
		print("test_daily_flow: %d checks, %d failures" % [checks, failures + 1])
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## A fresh save in English, so every label is checked in English.
func _reset() -> void:
	_clean()
	_seed({"lang": "en"})


func _seed(state: Dictionary) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": state}))
	f.close()


## Edits one saved value in place, the way a damaged file would look.
func _corrupt(key: String, sub: String, value: Variant) -> void:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	var state: Dictionary = v["state"]
	if state[key] is Dictionary:
		(state[key] as Dictionary)[sub] = value
	else:
		state[key] = value
	_seed(state)


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _fresh(today: int) -> Node:
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	scene.today_override = today
	root.add_child(scene)
	return scene


func _drop(scene: Node) -> void:
	scene.persist()
	root.remove_child(scene)
	scene.queue_free()
	await _settle(2)


func _play_move(s: Node, m: Array) -> void:
	if int(m[0]) < 0:
		s.add_rows()
	else:
		s.tap_tile(int(m[0]))
		s.tap_tile(int(m[1]))


func _run() -> void:
	await _flows()
	await _counting()
	await _damaged_daily()
	await _damaged_values()
	_clean()
	print("test_daily_flow: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Numbered board in progress, daily opened and left, relaunch, a different day.
func _flows() -> void:
	_reset()
	var s := _fresh(T)
	await _settle(4)
	s.start_board(7)
	s.qa_play_solution(3)
	var c7: Array = (s.st["cells"] as Array).duplicate()
	var m7: Array = (s.st["moves"] as Array).duplicate(true)
	s.play_daily()
	expect(s.daily_day == T and s.board_no == Daily.board_for(T), "play_daily opens today's board")
	expect(s.title_sub.text == "Board of the day", "the header reads Board of the day (%s)" % s.title_sub.text)
	s.qa_play_solution(2)
	var dc: Array = (s.st["cells"] as Array).duplicate()
	var dm: Array = (s.st["moves"] as Array).duplicate(true)
	s.next_board()
	expect(s.daily_day == -1 and s.board_no == 7, "next_board leaves the daily for the numbered board")
	expect(s.st["cells"] == c7 and s.st["moves"] == m7, "the numbered board comes back with exactly the same cells and moves")
	expect(s.title_sub.text == "Board 7", "the header reads the numbered board again (%s)" % s.title_sub.text)
	# An unfinished daily resumes with its exact moves, and it survives a relaunch.
	s.play_daily()
	expect(s.daily_day == T and s.st["cells"] == dc and s.st["moves"] == dm, "play_daily resumes the unfinished daily exactly")
	s.next_board()
	await _drop(s)
	var r := _fresh(T)
	await _settle(4)
	expect(r.board_no == 7 and r.daily_day == -1 and r.st["cells"] == c7 and r.st["moves"] == m7, "after a relaunch the numbered board is shown")
	r.play_daily()
	expect(r.daily_day == T and r.st["cells"] == dc and r.st["moves"] == dm, "after a relaunch the daily resumes its exact moves")
	r.next_board()
	# A different day starts fresh; the numbered board is still kept.
	r.today_override = T + 1
	r.play_daily()
	expect(r.daily_day == T + 1 and (r.st["moves"] as Array).is_empty(), "a different day starts fresh")
	r.next_board()
	expect(r.board_no == 7 and r.st["cells"] == c7 and r.st["moves"] == m7, "the numbered board is still kept after the new day")
	# Relaunch in the middle of a daily keeps the daily and the put-aside board.
	r.play_daily()
	r.qa_play_solution(1)
	var mid_cells: Array = (r.st["cells"] as Array).duplicate()
	await _drop(r)
	var q := _fresh(T + 1)
	await _settle(4)
	expect(q.daily_day == T + 1 and q.st["cells"] == mid_cells, "relaunch in the middle of a daily keeps the daily board")
	q.next_board()
	expect(q.board_no == 7 and q.st["cells"] == c7, "relaunch keeps the numbered board put aside")
	await _drop(q)

	# A numbered board already won: the daily opens and next_board goes to the next number.
	_reset()
	var w := _fresh(T)
	await _settle(4)
	w.start_board(7)
	w.qa_play_solution(500)
	expect(R.won(w.st), "board 7 is cleared")
	w.play_daily()
	w.next_board()
	expect(w.daily_day == -1 and w.board_no == 8 and (w.st["moves"] as Array).is_empty(), "a won numbered board is not brought back; the next number starts")
	await _drop(w)


## A cleared board counts once: winning again, after undo, a replayed daily or a restart.
func _counting() -> void:
	_reset()
	var s := _fresh(T)
	await _settle(4)
	s.start_board(7)
	var base: int = s.boards_cleared
	s.qa_play_solution(500)
	expect(s.boards_cleared == base + 1, "winning counts the numbered board")
	var last: Array = (s.st["moves"] as Array).back()
	s.undo()
	_play_move(s, last)
	expect(R.won(s.st) and s.boards_cleared == base + 1, "a win undone and won again counts once")

	s.play_daily()
	var day_base: int = s.boards_cleared
	s.qa_play_solution(500)
	expect(s.boards_cleared == day_base + 1 and s.daily_cleared.has(T), "winning the board of the day counts it")
	expect(s.daily_cleared.count(T) == 1, "the day is marked once")
	s.next_board()
	s.play_daily()
	s.qa_play_solution(500)
	expect(s.boards_cleared == day_base + 1 and s.daily_cleared.count(T) == 1, "replaying a cleared daily does not count again")
	s.restart_board()
	s.qa_play_solution(500)
	expect(s.boards_cleared == day_base + 1, "restart on a cleared daily and winning again does not count again")
	await _drop(s)


## Damaged daily_game: the put-aside numbered board still comes back with its moves.
func _damaged_daily() -> void:
	_reset()
	var d := _fresh(T)
	await _settle(4)
	d.start_board(7)
	d.qa_play_solution(3)
	var c7: Array = (d.st["cells"] as Array).duplicate()
	var m7: Array = (d.st["moves"] as Array).duplicate(true)
	d.play_daily()
	d.qa_play_solution(2)
	d.next_board()
	await _drop(d)
	_corrupt("daily_game", "moves", "junk")
	var e := _fresh(T)
	await _settle(4)
	expect(e.board_no == 7 and e.daily_day == -1 and e.st["cells"] == c7 and e.st["moves"] == m7, "damaged daily moves: the numbered board still comes back with its moves")
	e.play_daily()
	expect(e.daily_day == T and (e.st["moves"] as Array).is_empty(), "damaged daily moves: the day starts fresh")
	await _drop(e)

	# Damaged put-aside moves while on the board of the day: the numbered board comes back playable.
	_reset()
	var f := _fresh(T)
	await _settle(4)
	f.start_board(7)
	f.qa_play_solution(3)
	f.play_daily()
	await _drop(f)
	_corrupt("home_game", "moves", "junk")
	var g := _fresh(T)
	await _settle(4)
	expect(g.daily_day == T, "the board of the day is kept")
	g.next_board()
	expect(g.board_no == 7 and R.valid(g.st), "damaged put-aside moves: the numbered board comes back playable")
	await _drop(g)


## Wrong types and extreme numbers in the saved values load into a playable board.
func _damaged_values() -> void:
	var variants := [
		{"daily": "soon", "daily_cleared": "many", "home_game": "junk", "lang": 42, "home_board": "x", "board_no": 9},
		{"daily": 1e30, "daily_cleared": [1e30, "a", null, -3, 1.5, [2]], "home_game": [1, 2], "lang": "zz-unknown", "home_board": -1e30, "board_no": 1e30},
		{"daily": -7, "daily_cleared": {"x": 1}, "home_game": {"moves": "nope", "recorded": "yes"}, "lang": "", "home_board": 99999999, "board_no": -4, "moves": "bad"},
		{"daily": 10374, "daily_cleared": [], "home_game": {"moves": [[0, 0], [9, 9]], "recorded": true}, "lang": null, "home_board": 7, "board_no": 10374, "moves": [[1, 2]]},
		{"daily": 3, "daily_game": 5, "daily_cleared": [1e308, -1e308], "home_game": {"moves": [[-1, -1]]}, "lang": "en", "board_no": 12000, "moves": [[1e30, 2]]},
	]
	for i in variants.size():
		_clean()
		_seed(variants[i])
		var s := _fresh(T)
		await _settle(4)
		var label := "damaged save %d" % (i + 1)
		expect(R.valid(s.st), "%s loads a valid board" % label)
		expect(s.board_no >= 1 and s.board_no <= R.MAX_BOARD, "%s: board number in range (%d)" % [label, s.board_no])
		expect(s.status_text() != "", "%s: the status line is set" % label)
		var pairs: Array = R.legal_pairs(s.st["cells"])
		if not pairs.is_empty():
			var before := R.remaining(s.st)
			s.tap_tile(pairs[0][0])
			s.tap_tile(pairs[0][1])
			expect(R.remaining(s.st) == before - 2, "%s: the board is playable" % label)
		s.hint()
		s.play_daily()
		expect(R.valid(s.st), "%s: the board of the day is playable too" % label)
		await _drop(s)
