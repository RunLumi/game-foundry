extends SceneTree
## Saves of versions 1.0.1 and 1.0.2 open in this version: the turn goes on, records stay, and a backup
## text carries everything to another phone.
const Records = preload("res://scripts/records.gd")
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _open(state: Dictionary) -> Node:
	var f := FileAccess.open(Records.SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": state}))
	f.close()
	if FileAccess.file_exists(Records.SAVE + ".bak"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Records.SAVE + ".bak"))
	var g: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	for i in 3:
		await process_frame
	return g


func _close(g: Node) -> void:
	g.queue_free()
	for i in 3:
		await process_frame


func _run() -> void:
	# As main.gd of 1.0.2 wrote it.
	var old := {"scores": [2150, 1800], "turn": 0, "cpu": true, "left": 3, "dice": [1, 5, 2], "mask": 3, "points": 300,
		"target": 3000, "personality": 2, "odds": true, "journal": ["You · +350"], "note": "x", "kept_faces": [3, 3, 3], "turns": 9,
		"best_turn": 1250, "matches": ["You · 3,050 to 2,000 · 13 turns", "Bold Ben · 10,250 to 8,900 · 21 turns", "nonsense"],
		"coach": 3, "reduced_motion": true, "wins": [1, 4, 2], "fewest_turns": 13}
	var g: Node = await _open(old)
	expect(g.game.seats[0]["score"] == 2150 and g.game.seats[1]["score"] == 1800 and g.game.seat == 0, "the scores are there")
	expect(g.game.dice == [1, 5, 2] and g.mask == 3 and g.game.points == 300 and g.game.kept == [3, 3, 3], "the turn goes on with the same dice")
	expect(g.game.brains == [-1, 2] and g.chosen == [2] and g.game.house["goal"] == 3000 and g.house["goal"] == 3000, "same opponent, same goal")
	expect(R.preset_of(g.game.house) == "table" and not g.game.traced, "same rules; the account is not shown for a match half played before")
	expect(g.records.wins == [1, 4, 2, 0] and g.records.best_turn == 1250 and g.records.fewest_turns == 7, "records stay (turns are now your own)")
	expect(g.records.history == [[true, 3050, 2000, 7], [false, 8900, 10250, 11]], "finished matches stay: %s" % [g.records.history])
	expect(g.reduced_motion and g.coach == 3 and g.lang == "" and not g.on_pad, "settings stay")
	g.side_key()
	expect(g.game.seats[0]["score"] == 2600, "banking adds to it")
	g.pad.start(g.house, ["A", "B"])
	g.pad.type_points(500)
	g.pad.bank()
	var text := Records.backup(g.snapshot())
	var want := JSON.stringify(g.snapshot(), "", true)
	await _close(g)
	g = await _open({"scores": [0, 0], "turn": 1, "cpu": false, "left": 6, "dice": [], "mask": 0, "points": 0})
	expect(g.game.brains == [-1, -1] and g.game.seat == 1, "two players on one phone, the second to roll")
	expect(g.records.wins == [0, 0, 0, 0] and g.records.history.is_empty(), "a save without records opens")
	for junk in ["", "hello", "FARKLE-TABLE-1:", "FARKLE-TABLE-1:12:AAAA", "FARKLE-TABLE-1:99999999999:AAAA", text.left(text.length() / 2), text.replace("FARKLE", "YATZY")]:
		expect(not g.restore(junk), "no backup: %s" % junk.left(30))
	expect(g.game.brains == [-1, -1], "and nothing was changed")
	expect(g.restore("  " + text + "\n"), "a backup is taken over")
	expect(JSON.stringify(g.snapshot(), "", true) == want, "everything in it is back")
	await _close(g)
	# Between two turns: nothing on the table, and looking at the rules must not start the match again.
	g = await _open({"scores": [6150, 4800], "turn": 0, "cpu": true, "left": 6, "dice": [], "mask": 0, "points": 0, "turns": 22, "personality": 1})
	expect(g.started(), "a match from 1.0 counts as begun")
	g.sheets._to_rules("menu")
	g.house["open"] = 500
	g.sheets._rules_changed()
	expect(g.game.seats[0]["score"] == 6150 and g.game.house["open"] == 0, "changing the rules leaves it alone")
	var wrapped := ""
	var whole := Records.backup(g.snapshot())
	for i in range(0, whole.length(), 70):
		wrapped += whole.substr(i, 70) + "\r\n"
	g.set_language("de")
	expect(g.restore(wrapped), "a backup broken into lines is taken over")
	g.sheets.open_backup(false)
	expect(g.sheets.is_open(), "and the sheet on screen is the one the game knows")
	await _close(g)
	for junk in [{"match": 3}, {"match": {"seats": [], "brains": []}}, {"scores": "x"}, {"match": {"seats": [{}, {}], "brains": [-1, 1], "dice": [9, 9], "left": 2}, "records": [], "pad": {"seats": [{}], "log": [[5, 1, 1]]}, "on_pad": true}]:
		g = await _open(junk)
		expect(g.game.seats.size() == 2 and g.screen != null, "a strange save opens a playable table")
		g.main_key()
		await _close(g)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Records.SAVE))
	print("test_old_save checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
