extends SceneTree
## The game on its real screen: a turn by hand, the hint, a farkle, a whole match against computers, the
## same match with their dice, the score pad, and what is saved at every point.
const R = preload("res://scripts/rules.gd")
const Records = preload("res://scripts/records.gd")
const Bone = preload("res://scripts/bone.gd")
var checks := 0
var failures := 0
var g: Node


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		push_error("FAIL: scene watchdog")
		quit(1))
	call_deferred("_run")


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _wipe() -> void:
	for p in [Records.SAVE, Records.SAVE + ".bak", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _open() -> void:
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	await _settle()


func _reopen() -> void:
	g.queue_free()
	await _settle()
	await _open()


func plain(d: Dictionary) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(d)), "", true)


func _run() -> void:
	_wipe()
	root.size = Vector2i(414, 896)
	await _open()
	g.reduced_motion = true
	expect(not g.on_pad and g.game.seat == 0 and not g.sheets.is_open(), "the game opens on the table, ready to roll")
	expect(g.screen.dice[0] is Bone and g.screen.key_main.text == "Roll 6 dice", "six dice and one key")
	# A turn by hand.
	g.game.start(g.house, [-1, 1], 5)
	g.main_key()
	var tries := 0
	while g.game.dice.is_empty() and tries < 40:
		tries += 1
		g.game.start(g.house, [-1, 1], 5 + tries)
		g.lost_dice = []
		g.main_key()
	expect(g.is_live() and g.coach >= 1, "a roll with a score waits for the player")
	expect(g.screen.key_main.disabled and g.screen.key_side.disabled, "nothing chosen: neither keep nor bank")
	g.show_hint()
	expect(g.hint_mask != 0 and g.mask == 0 and g.note != "", "the hint points and explains, and chooses nothing")
	g.show_hint()
	expect(g.mask != 0 and g.hint_mask == 0 and not g.screen.key_main.disabled, "a second press takes those dice")
	var points := R.score(R.subset(g.game.dice, g.mask), g.house)
	var saved := plain(g.game.to_dict())
	await _reopen()
	g.reduced_motion = true
	expect(plain(g.game.to_dict()) == saved and g.mask != 0, "closing the app in the middle of a turn loses nothing")
	g.side_key()
	expect(g.game.seats[0]["score"] == points and g.game.seat == 1, "banked, and the computer is next")
	expect(g.records.faces[0].reduce(func(a: int, b: int) -> int: return a + b) >= 6, "the dice are counted")
	g.main_key()
	expect(g.game.seat == 0 or g.game.over(), "the computers' turns can be skipped")
	# A farkle.
	g.game.start(g.house, [-1, -1], 5)
	g.game.points = 300
	g.game.left = 2
	g.game.dice = [2, 3]
	g._farkled(2)
	expect(g.game.seats[0]["score"] == 0 and g.game.seat == 1 and g.note.contains("44") and g.note.contains("300"), "a farkle says how likely it was: " + g.note)
	# A whole match with three computers, played by the hints.
	var h := R.preset("bonus")
	h["goal"] = 3000
	g.house = h
	g.chosen = [0, 2, 3]
	var games: int = g.records.games
	g.new_match()
	_play()
	expect(g.game.over() and g.records.games == games + 1 and g.records.history.size() > 0, "the match ends and is remembered")
	expect(g.review.completions() == g.records.games, "finished matches count for the review request")
	await _settle(8)
	await create_timer(0.3).timeout
	expect(g.sheets.page == "result", "the result opens by itself")
	expect(g.sheets.sheet_has("PlayAgain") and g.sheets.sheet_has("SwapDice"), "one can play again, also with the other dice")
	var counted: Array = g.records.faces.duplicate(true)
	var old_streams: Array = g.game.streams.duplicate()
	g.swap_dice(2)
	expect(g.game.streams[0] == old_streams[2] and g.game.replay and g.game.seat == 0, "the player now has the third chair's dice")
	_play()
	expect(g.records.games == games + 1 and g.records.faces == counted, "a replay counts neither as a match nor as new dice")
	# House rules change a match nobody has begun, not one in progress.
	g.sheets.close_all()
	g.new_match()
	g.house["open"] = 1000
	g.sheets._rules_changed()
	expect(g.game.house["open"] == 1000, "new rules apply at once to an untouched match")
	g.roll()
	g.house["open"] = 0
	g.sheets._rules_changed()
	expect(g.game.house["open"] == 1000 or g.game.log.is_empty() and g.game.roll_no == 0, "a match in progress keeps its rules")
	g.sheets.close_all()
	# The score pad.
	g.show_pad(true)
	expect(g.sheets.page == "people" and not g.on_pad, "the first visit asks who is rolling")
	g.sheets.people = ["Rosa"]
	g.sheets.open_people(false)
	expect(g.sheets.people.size() == 1, "one person can use the pad alone")
	# The keyboard takes 45 % of the screen: the last of eight names must stay above it.
	g.sheets.people = ["A", "B", "C", "D", "E", "F", "G", "H"]
	g.sheets.open_people(false)
	await _settle()
	var fields: Array = g.sheet_layer.find_children("*", "LineEdit", true, false)
	fields[7].grab_focus()
	await _settle()
	var free: float = root.get_visible_rect().size.y * 0.55
	g.sheets.keyboard = func() -> int: return int(root.size.y * 0.45)
	await _settle(12)
	var field: Rect2 = fields[7].get_global_rect()
	expect(field.end.y <= free and field.end.y <= g.sheets._scroll.get_global_rect().end.y + 1.0 and g.sheets._panel.get_global_rect().position.y >= 0.0,
		"the name being typed is above the keyboard (%d of %d; sheet from %d)" % [field.end.y, free, g.sheets._panel.get_global_rect().position.y])
	g.sheets.keyboard = func() -> int: return 0
	await _settle(6)
	expect(g.sheets._panel.get_global_rect().end.y > root.get_visible_rect().size.y - 14.0, "and the sheet sits down again")
	g.start_pad(["Rosa", "Tom"])
	g.pad_add(1)
	g.pad_roll_on()
	g.pad_add(5)
	g.pad_bank()
	g.pad_farkle()
	expect(g.pad.seats[0]["score"] == 150 and g.pad.seat == 0 and g.pad.log.size() == 2, "a turn and a farkle on the pad")
	saved = plain(g.pad.to_dict())
	await _reopen()
	expect(g.on_pad and plain(g.pad.to_dict()) == saved, "the pad is there again after a restart")
	g.pad_undo()
	g.pad_undo()
	expect(g.pad.seats[0]["score"] == 0 and g.pad.total() == 150, "and can still be taken back")
	g._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not g.on_pad, "Back leads from the pad to the table")
	# A damaged save falls back to the one before.
	g.persist()
	g.persist()
	g.queue_free()
	await _settle()
	var f := FileAccess.open(Records.SAVE, FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"state\": {\"ma")
	f.close()
	await _open()
	expect(g.pad.seats.size() == 2, "a torn save file falls back to the last good one")
	g.queue_free()
	await _settle()
	_wipe()
	print("test_scene checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)


func _play() -> void:
	for guard in 4000:
		if g.game.over():
			return
		if g.game.is_computer():
			g.skip_computers()
		elif g.game.dice.is_empty():
			g.roll()
		else:
			var top: Dictionary = g.game.odds().choices(g.game.dice, g.game.points)[0]
			g.mask = top["mask"]
			if top["bank"] >= top["roll"] and g.game.can_bank(top["total"]):
				g.keep(true)
			else:
				g.keep(false)
	expect(false, "the match ends")
