extends SceneTree
## The tray under the board: the die keeps one place and grows where the page has the height;
## beside it stand the choices or, with nothing to choose, the latest rolls, which are read
## from the game's own log and so are right after a restart. The courtyard is drawn again only
## when it changes.
const R = preload("res://scripts/rules.gd")
const Rolls = preload("res://scripts/rolls.gd")
const Save = preload("res://scripts/save.gd")
const Display = preload("res://scripts/kit/display.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		push_error("tray watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 4) -> void:
	for i in frames:
		await process_frame


func _wipe() -> void:
	for path in [Save.PATH, Save.PATH + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _log_reading() -> void:
	for no in 20:
		var st := R.new_game(900 + no, [true, true, no % 2 == 0, true], 4, no % 3 == 0, true, 0)
		var seen: Array = []
		var rng := RandomNumberGenerator.new()
		rng.seed = no
		for i in 160:
			if R.is_over(st):
				break
			if st["die"] == 0:
				st = R.roll(st)
				seen.append([st["last"]["side"], st["last"]["die"]])
			else:
				var c := R.choices(st)
				st = R.move(st, c[rng.randi_range(0, c.size() - 1)])
		var read := Rolls.all(st)
		expect(read == seen, "game %d: the rolls read from the log are the rolls made" % no)
		var counts := [[0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0]]
		for r in read:
			counts[r[0]][r[1] - 1] += 1
		expect(counts == st["counts"], "game %d: they agree with the dice record" % no)


func _run() -> void:
	Display.clear_saved()
	_wipe()
	_log_reading()
	root.size = Vector2i(414, 896)
	var s: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(s)
	await _settle(6)
	expect(s.rolls.visible and s.rolls.shown().is_empty(), "before the first roll the tray holds the die alone")
	var dies := {}
	for size in [Vector2i(414, 896), Vector2i(375, 667)]:
		root.size = size
		await _settle()
		var at := {}
		for state in ["roll", "choose", "capture"]:
			s.qa_mode(state)
			s.sheets.close_sheets()
			await _settle()
			at[state] = s.die_btn.get_global_rect()
			expect(s.rolls.visible == s.cards.is_empty(), "%s: rolls or choices, never both" % state)
			for c in s.cards:
				expect(is_equal_approx(c.size.y, s.die_btn.size.y), "%s: a card is as tall as the die" % state)
		expect(at["roll"].is_equal_approx(at["choose"]) and at["roll"].is_equal_approx(at["capture"]), "%s: the die keeps its place and size" % size)
		dies[size.y] = at["roll"].size.y
		var board: Rect2 = s.board.get_global_rect()
		expect(s.board.cell * 15.0 >= minf(board.size.x, board.size.y) - 8.0, "%s: the board is not smaller for it" % size)
	expect(dies[896] >= 90.0, "a tall phone shows a large die (%d pt)" % dies[896])
	expect(dies[667] >= 56.0, "a short phone keeps the old size (%d pt)" % dies[667])
	root.size = Vector2i(414, 896)
	s.qa_mode("roll")
	await _settle()
	var all := Rolls.all(s.st)
	var shown: Array = s.rolls.shown()
	expect(shown.size() >= 5 and shown.size() <= Rolls.MOST, "several rolls are shown (%d)" % shown.size())
	for i in shown.size():
		expect(shown[i] == all[all.size() - 1 - i], "roll %d from the end is right" % i)
	var spoken: String = s.rolls.accessibility_name
	expect(spoken.contains(s.side_name(shown[0][0])) and spoken.contains(str(shown[0][1])), "a screen reader hears the latest rolls: %s" % spoken)
	s.persist()
	s._adopt(Save.read())
	await _settle()
	expect(s.rolls.shown() == shown, "the same rolls after a restart")
	var drawn := [0]
	s.board.ground.draw.connect(func() -> void: drawn[0] += 1)
	for i in 5:
		s.board.queue_redraw()
		await process_frame
	expect(drawn[0] == 0, "the courtyard is not drawn again when only marks change (%d)" % drawn[0])
	s.queue_free()
	await _settle(2)
	Display.clear_saved()
	_wipe()
	print("tray checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
