extends SceneTree
## Two games, one save: each keeps its own deal, moves, undo history, record, coach step and cleared
## daily deals; changing games never counts a deal as played; a daily deal open in one game leaves
## the other alone; a save from before the two games (flat, no "games" key) opens as TriPeaks with
## everything intact; damaged "games" and "on_table" values never crash and still give a table to play.
const G = preload("res://scripts/golf_rules.gd")
const Tri = preload("res://scripts/rules.gd")
const TriSolver = preload("res://scripts/solver.gd")
const Deals = preload("res://scripts/deals.gd")
const GolfDeals = preload("res://scripts/golf_deals.gd")
const SAVE := "user://tripeaks_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(55.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: games keep watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _write(state: Variant) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": state}))
	f.close()


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _spawn() -> Node:
	var s: Node = load("res://scenes/main.tscn").instantiate()
	s.instant = true
	root.add_child(s)
	await _settle(4)
	return s


func _close(s: Node) -> void:
	s.queue_free()
	await _settle(2)


func _tap(scene: Node, m: Dictionary) -> void:
	if m["t"] == "draw":
		scene.board.stock_btn.pressed.emit()
	else:
		scene.face(scene.st["tab"][m["i"]]).pressed.emit()


## The first legal move, or the stock when nothing fits.
func _first(scene: Node) -> Dictionary:
	var legal: Array = scene.rules.legal_moves(scene.st)
	return legal[0] if not legal.is_empty() else {"t": "draw"}


func _play_n(scene: Node, n: int) -> void:
	for k in n:
		if scene.done or not scene.rules.legal_moves(scene.st).is_empty() or scene.rules.can_draw(scene.st):
			_tap(scene, _first(scene))


func _snap(scene: Node) -> Dictionary:
	return {"game": scene.game_id, "key": scene.rules.key(scene.st), "moves": scene.moves,
		"undo": scene.undo_stack.size(), "deal": scene.deal_no, "played": scene.games_played,
		"won": scene.games_won, "coach": scene.coach_step, "cleared": scene.daily_cleared.duplicate(),
		"daily": scene.daily_day, "done": scene.done}


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = await _spawn()
	# TriPeaks: deal 5, four real moves along a winning line.
	scene.new_deal(5)
	var tri_line: Array = TriSolver.solve(scene.start_st)
	for k in 4:
		_tap(scene, tri_line[k])
	var tri_snap := _snap(scene)
	expect(tri_snap["moves"] == 4 and tri_snap["undo"] == 4 and tri_snap["deal"] == 5, "TriPeaks: four moves on deal 5")
	# Golf: a fresh deal, three moves. Changing game keeps TriPeaks where it was.
	scene.change_game("golf")
	expect(scene.game_id == "golf" and scene.moves == 0 and scene.deal_no == 1, "Golf starts fresh, on deal 1")
	scene.new_deal(9)
	_play_n(scene, 3)
	var golf_snap := _snap(scene)
	expect(golf_snap["moves"] == 3 and golf_snap["deal"] == 9, "Golf: three moves on deal 9")
	expect(golf_snap["played"] == 0 and tri_snap["played"] == 0, "changing game and playing moves does not count a deal as played")
	# Back and forth, playing a little in each on every visit.
	scene.change_game("tripeaks")
	expect(_snap(scene) == tri_snap, "TriPeaks is back exactly as it was left")
	_play_n(scene, 2)
	tri_snap = _snap(scene)
	scene.change_game("golf")
	expect(_snap(scene) == golf_snap, "Golf is back exactly as it was left")
	_play_n(scene, 1)
	golf_snap = _snap(scene)
	scene.change_game("tripeaks")
	expect(_snap(scene) == tri_snap and tri_snap["moves"] == 6, "TriPeaks keeps its six moves")
	# A daily deal in TriPeaks, finished; Golf's daily deals stay untouched.
	scene.today_override = 25
	scene.play_daily()
	expect(scene.daily_day == 25 and scene.deal_no == Deals.daily(25), "TriPeaks: today's deal is on the table")
	_play_n(scene, 2)
	var daily_open := _snap(scene)
	scene.change_game("golf")
	expect(scene.daily_day == -1 and scene.daily_cleared.is_empty() and _snap(scene) == golf_snap, "Golf is not touched by TriPeaks' daily deal")
	scene.change_game("tripeaks")
	expect(_snap(scene) == daily_open, "TriPeaks' daily deal is still open")
	scene.restart_deal()
	for m in TriSolver.solve(scene.start_st):
		_tap(scene, m)
	expect(scene.done and scene.daily_cleared == [25], "clearing today's TriPeaks deal marks the day")
	var tri_won: int = scene.games_won
	var tri_played: int = scene.games_played
	expect(tri_won == 1 and tri_played == 1, "and counts one deal, won")
	scene.change_game("golf")
	scene.change_game("tripeaks")
	expect(scene.games_played == tri_played and scene.daily_cleared == [25], "changing games does not count it again or lose the mark")
	# A daily deal open in Golf too, then both games are reopened from the save.
	scene.change_game("golf")
	scene.today_override = 25
	scene.play_daily()
	expect(scene.daily_day == 25 and scene.deal_no == GolfDeals.daily(25) and scene.game_id == "golf", "Golf: today's deal is on the table as well")
	_play_n(scene, 2)
	var golf_daily := _snap(scene)
	scene.change_game("tripeaks")
	expect(scene.daily_cleared == [25] and scene.done and scene.deal_no == Deals.daily(25), "TriPeaks still shows its own cleared daily deal, not Golf's")
	scene.change_game("golf")
	expect(_snap(scene) == golf_daily, "Golf's daily deal is kept")
	# Reopen: both games come back as they were.
	scene.change_game("tripeaks")
	var before_tri := _snap(scene)
	scene.change_game("golf")
	var before_golf := _snap(scene)
	var total: int = scene.total_played()
	expect(total == before_tri["played"] + before_golf["played"], "total_played() is the sum of both games (%d)" % total)
	await _close(scene)
	scene = await _spawn()
	expect(_snap(scene) == before_golf and scene.game_id == "golf", "after reopening, Golf is on the table as it was")
	scene.change_game("tripeaks")
	expect(_snap(scene) == before_tri, "after reopening, TriPeaks is as it was, with its cleared day")
	expect(scene.total_played() == total, "and the total is the same")
	await _close(scene)

	# A save from before two games: flat, no "games" key, with the daily keys.
	var st := Tri.deal(39)
	var undo: Array = []
	for m in Tri.autoplay(st).slice(0, 6):
		undo.append({"state": st, "moves": undo.size()})
		st = Tri.apply(st, m)
	var home := Tri.deal(12)
	home = Tri.apply(home, Tri.legal_moves(home)[0])
	_write({"deal_no": 39, "coach": 3, "reduced_motion": true, "four_colour": true, "lang": "",
		"games_played": 9, "games_won": 4, "best_moves": 40, "recorded": false,
		"daily_cleared": [19, 21], "home_deal": 12,
		"home_game": {"deal": 12, "state": home, "moves": 1, "done": false, "undo": [], "counted": false},
		"game": {"deal": 39, "state": st, "moves": 6, "done": false, "undo": undo}})
	scene = await _spawn()
	expect(scene.game_id == "tripeaks" and scene.deal_no == 39 and scene.moves == 6, "an old save opens as TriPeaks, where it was")
	expect(scene.undo_stack.size() == 6 and scene.rules.key(scene.st) == Tri.key(st), "with its undo history")
	expect(scene.games_played == 9 and scene.games_won == 4 and scene.best_moves == 40, "with its record")
	expect(scene.daily_cleared == [19, 21] and scene.home_deal == 12 and int(scene.home_game["deal"]) == 12, "with its cleared days and the numbered deal kept for later")
	expect(scene.four_colour and scene.reduced_motion and scene.coach_step == 3, "with its settings and coach")
	scene.change_game("golf")
	expect(scene.game_id == "golf" and scene.deal_no == 1 and scene.moves == 0 and scene.games_played == 0 and scene.undo_stack.is_empty(), "Golf is fresh")
	scene.change_game("tripeaks")
	expect(scene.deal_no == 39 and scene.moves == 6, "and TriPeaks is still where it was after visiting Golf")
	await _close(scene)

	# Damaged values never crash, and always leave a table that can be played.
	var damaged: Array = [
		{"games": "string", "on_table": 5},
		{"games": 4, "on_table": null},
		{"games": {"tripeaks": 7, "golf": null, "nope": {"deal_no": 3}}, "on_table": "nope"},
		{"games": {"golf": {"deal_no": "x", "game": {"state": "bad"}, "daily_cleared": "x"}}, "on_table": "golf"},
		{"games": null},
		{"games": {"tripeaks": {"deal_no": 1e30, "game": [1, 2]}, "golf": {"game": {"deal": 3, "state": {"tab": []}, "moves": "many"}}}, "on_table": ["golf"]},
		{"games": {"golf": {"games_played": "x", "games_won": -4, "best_moves": 1e12, "home_game": "nope", "daily_cleared": [null, "a", 5.5, 1e9]}}, "on_table": "golf"},
	]
	var expect_game := ["tripeaks", "tripeaks", "tripeaks", "golf", "tripeaks", "tripeaks", "golf"]
	for k in damaged.size():
		_write(damaged[k])
		scene = await _spawn()
		var tag := "damaged save %d" % (k + 1)
		expect(is_instance_valid(scene) and scene.board != null, "%s: the table opens" % tag)
		expect(scene.game_id == expect_game[k], "%s: opens as %s (%s)" % [tag, expect_game[k], scene.game_id])
		expect(scene.rules.valid(scene.st), "%s: the position is a real one" % tag)
		var moves_before: int = scene.moves
		var legal: Array = scene.rules.legal_moves(scene.st)
		if not legal.is_empty() or scene.rules.can_draw(scene.st):
			_tap(scene, _first(scene))
			expect(scene.moves == moves_before + 1, "%s: a move can be made" % tag)
		else:
			expect(scene.stuck() or scene.done, "%s: nothing to play only when stuck or cleared" % tag)
		expect(scene.games_won <= scene.games_played and scene.best_moves >= 0 and scene.coach_step >= 0, "%s: the record is sane" % tag)
		await _close(scene)
	_clean()
	print("test_games_keep: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
