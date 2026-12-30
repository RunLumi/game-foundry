extends SceneTree
## The dice of the day and the player's own game side by side: each comes back exactly, also after
## a restart; a day counts once; the same dice again change no record; Maren's result with the
## same dice is repeatable. Also: Undo ends with the game, and records survive a damaged game.
const R = preload("res://scripts/rules.gd")
const Daily = preload("res://scripts/daily.gd")
const MarenPar = preload("res://scripts/maren_par.gd")
const SAVE := "user://playtest_v1.json"
const DAY := 41
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _clear() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func _open(day: int = DAY) -> Node:
	var g: Node = load("res://scenes/main.tscn").instantiate()
	g.today_override = day
	root.add_child(g)
	await _settle()
	return g


func _again(g: Node, day: int = DAY) -> Node:
	g.queue_free()
	await _settle(2)
	return await _open(day)


## The game on the table without what may differ after a trip through the file.
func _table(g: Node) -> String:
	return JSON.stringify(g.snapshot(), "", true)


func _records(g: Node) -> Array:
	return [g.games, g.best.duplicate(), g.wins, g.losses, g.results.duplicate(), g.rolled.duplicate(true), g.daily_done.duplicate()]


## What known dice may never change.
func _protected(g: Node) -> Array:
	return [g.best.duplicate(), g.wins, g.losses, g.daily_done.duplicate()]


func _says(g: Node, text: String) -> bool:
	return g.sheet_layer.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == text)


func _finish(g: Node) -> void:
	while not g.is_over():
		g.roll()
		g.score_box(R.legal_boxes(g.style, g.dice, g.cards[g.turn])[0], true)
	await _settle()


func _run() -> void:
	_clear()
	var g: Node = await _open()
	# A Nordic game in the middle of a turn, with a chance to undo gone and dice kept.
	g.start_game(0, R.NORDIC, 123)
	g.qa_play_moves(3)
	g.roll()
	g.toggle_hold(2)
	var own := _table(g)
	g.play_daily()
	expect(g.day == DAY and g.style == R.CLASSIC and g.mode == 0 and g.cards[0].is_empty(), "the dice of the day start a Classic game")
	expect(g.seed_no == Daily.seed_for(DAY), "with the seed of the day")
	g.qa_play_moves(2)
	g.roll()
	var daily := _table(g)
	g = await _again(g)
	expect(_table(g) == daily, "a restart keeps the daily game")
	g.leave_daily()
	expect(_table(g) == own, "your own game comes back exactly")
	g = await _again(g)
	expect(_table(g) == own, "and stays after a restart")
	g.play_daily()
	expect(_table(g) == daily, "the daily game waits where it was left")

	await _finish(g)
	expect(g.daily_done == [DAY] and g.games == 1 and g.results.size() == 1, "finishing marks the day and grows one leaf")
	expect(g.undo.is_empty(), "nothing to take back after the last box")
	g.undo_last()
	expect(g.is_over() and g.games == 1, "Undo cannot count a game twice")
	expect(g.sheets.page == "result", "the result opens")
	var par: int = g.par.total
	expect(par > 60 and par == MarenPar.play(Daily.seed_for(DAY), R.CLASSIC), "Maren's result with these dice is the same every time (%d)" % par)
	var threaded := MarenPar.new()
	threaded.begin(Daily.seed_for(DAY), R.CLASSIC)
	var waited := 0
	while not threaded.arrived() and threaded.total < 0 and waited < 6000:
		await process_frame
		waited += 1
	expect(threaded.total == par, "also when a thread works it out")

	var was := _protected(g)
	var score: int = g.total_of(0)
	g.play_again_same_dice()
	expect(g.replay and g.before == score and g.day == DAY, "the same dice again remember the last score")
	await _finish(g)
	expect(_protected(g) == was, "and set no best, win or loss and mark no day")
	expect(g.games == 2 and g.results.size() == 2, "but the finished game is a leaf")
	g.sheets.close_all()  # as its button does
	g.play_daily()
	expect(g.replay and g.cards[0].is_empty(), "a day already played opens as the same dice again")
	g.best[0] = 1
	await _finish(g)
	expect(g.best[0] == 1 and _says(g, "Best: 1"), "known dice set no best score, and the card does not claim one")
	g.best[0] = was[0][0]
	expect(_protected(g) == was, "nor anything else")
	g.leave_daily()
	expect(_table(g) == own, "your own game is still there")

	# The next day: yesterday's unfinished game gives way, your own game does not.
	g.play_daily()
	g.leave_daily()
	g = await _again(g, DAY + 1)
	g.play_daily()
	expect(g.day == DAY + 1 and g.seed_no == Daily.seed_for(DAY + 1) and not g.replay, "a new day has new dice")
	g.leave_daily()
	expect(_table(g) == own, "your own game is still there the next day")

	# A new game from the menu while the dice of the day are out keeps the daily game.
	g.play_daily()
	g.roll()
	daily = _table(g)
	g._open_menu(false)
	g.start_pending()
	expect(g.confirm_new and g.day == DAY + 1, "a new game asks first: it would end your own game")
	g.start_pending()
	expect(g.day == -1 and g.home_game.is_empty(), "then it starts")
	g.play_daily()
	expect(_table(g) == daily, "the daily game was put aside")
	g.leave_daily()

	# A finished own game is replaced by a fresh one, not shown again.
	await _finish(g)
	g.play_daily()
	g.leave_daily()
	expect(not g.is_over() and g.day == -1, "after a finished game a fresh one waits")

	await _reopened(g)
	_clear()
	print("test_daily_flow checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## The result card after a restart, over an open sheet, and older dice of the day.
func _reopened(g: Node) -> void:
	await _finish(g)
	var known: int = g.par.total
	g = await _again(g, DAY + 1)
	g.sheets.show_summary()
	expect(g.par.total == known and g.sheets.par_label.text.contains(str(known)), "after a restart the result still finds Maren's total")
	g.sheets.close_all()
	g.start_game(0, 0, 9)
	while not g.is_over():
		g.roll()
		g.score_box(R.legal_boxes(0, g.dice, g.cards[0])[0], true)
	g.open_help()
	await _settle(4)
	expect(g.sheets.page == "help", "the result does not push away an open sheet")
	g.sheets.close_all()
	g.start_game(0, 0, 10)
	g.play_daily()
	g.roll()
	g.today_override = DAY + 2
	g._open_menu(false)
	expect(g.sheet_layer.find_child("DailyButton", true, false) == null and g.sheet_layer.find_child("LeaveDailyButton", true, false) != null, "yesterday's unfinished dice are not dropped with one tap")
	g.sheets.close_all()
	g.today_override = DAY + 1
	g.leave_daily()
	await _damage(g)


## Each kind of damage costs only what it touches.
func _damage(g: Node) -> void:
	var was := _records(g)
	g.start_game(0, 0, 55)
	g.roll()
	g.score_box("chance", true)
	g.play_daily()
	var own: Dictionary = g.home_game.duplicate(true)
	var state: Dictionary = g.read_data()
	for spoil in [["cards", 7], ["dice", [9, 9]], ["style", "x"], ["held", 1e300], ["turn", -4]]:
		var bad := state.duplicate(true)
		bad[spoil[0]] = spoil[1]
		g = await _with(g, bad)
		expect(g.day == -1 and g.cards == own["cards"], "a damaged daily game (%s) gives your own game back" % spoil[0])
		expect(g.results == was[4] and g.best == was[1], "records stay (%s)" % spoil[0])
	for key in ["best", "results", "rolled", "daily_done", "home_game", "daily_game", "names", "undo", "seed", "lang", "coach", "same_dice", "before", "day"]:
		for value in [null, "x", 1e300, [], {}, [null, "y", {}, -5, 3.5], true]:
			var bad := state.duplicate(true)
			bad[key] = value
			g = await _with(g, bad)
			expect(g.page != null and g.rolled[0].size() == 6 and g.best.size() == 2, "opens with %s = %s" % [key, value])
			g.roll()
			g._open_menu(false)
			g.sheets.open_dice()
			g.sheets.close_all()
	g.queue_free()
	await _settle(2)


func _with(g: Node, state: Dictionary) -> Node:
	g.queue_free()
	await _settle(1)
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": state}))
	f.close()
	return await _open()
