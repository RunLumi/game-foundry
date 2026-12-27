extends SceneTree
## The Codewords scene on its real board: solving, undo, the save, auto-advance, the hint's two
## taps, today's puzzle in the menu, the hardware keyboard and the sheets.

const R = preload("res://scripts/rules.gd")
const Games = preload("res://scripts/games.gd")
const SaveFile = preload("res://scripts/save_file.gd")
const CLEAN_FILES := ["user://playtest_v1.json", "user://playtest_v1.json.tmp", "user://display.json",
	"user://feedback.json", "user://foundry_review_gate.json"]

var checks := 0
var failures := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _clean() -> void:
	for path in CLEAN_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: scene watchdog")
		quit(1))
	call_deferred("_run")


func _key(letter: String, pressed_key: int = -1, ctrl: bool = false, echo: bool = false) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = pressed_key if pressed_key >= 0 else KEY_A + R.LETTERS.find(letter)
	ev.physical_keycode = ev.keycode
	ev.pressed = true
	ev.echo = echo
	ev.ctrl_pressed = ctrl
	return ev


func _run() -> void:
	_clean()
	var scene = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await process_frame
	check(scene.page != null and scene.page.get_child_count() > 2, "scene builds controls")

	# Solve level 0 through the scene; the printed puzzle is kept.
	scene.level(0)
	var p = R.LEVELS[0]
	for n in range(1, 27):
		if p["answer"][n] != "" and not n in p["givens"]:
			scene.choose(n)
			scene.put(p["answer"][n])
	check(R.complete(p, scene.a), "solve through scene")
	check(scene.solved.has(0), "a printed puzzle is kept in solved")
	scene.undo()
	check(not R.complete(p, scene.a), "undo takes back the last letter")
	check(SaveFile.read().get("a", []).size() == 27, "save readback keeps the board")

	# Auto-advance: a letter moves the selection to the next open square in reading order.
	var p1 = R.LEVELS[1]
	scene.boards.erase("1")
	scene.level(1)
	check(scene.a == R.blank(p1), "level 1 starts blank")
	var n0: int = scene.selected
	check(n0 > 0, "blank board selects a code")
	var sq0: int = scene.square
	scene.put(p1["answer"][n0])
	var q: int = R.next_square(p1, scene.a, sq0)
	var expect_sel: int = p1["codes"][q] if q >= 0 else n0
	check(scene.selected == expect_sel, "selection moves to the next open code")
	scene.undo()
	check(scene.selected == n0, "undo reselects the changed code")
	check(scene.a == R.blank(p1), "undo restores blank board")

	# Hint: two presses per step (the first shows, the second writes); printed within 52 presses.
	var hints := 0
	while not R.complete(p1, scene.a) and hints < 52:
		scene.hint()
		hints += 1
	check(R.complete(p1, scene.a), "hints complete level 1 within 52 presses")
	check(scene.hint_btn.disabled, "hint disabled once printed")
	check(scene.history.size() > 0, "hint presses are undoable")

	# Today's puzzle: a shortcut in the menu, indexed by the daily order.
	check(scene.today_index() == Games.daily(scene.game_id, scene.today()), "today index uses the daily order")
	scene.sheets.open_menu()
	await process_frame
	var today_btn = scene.find_child("TodayButton", true, false)
	check(today_btn != null and today_btn.text.contains("Today"), "menu shows today's puzzle button")
	scene.sheets.close_sheets()

	# Hardware keyboard: letters fill the chosen number, Ctrl+Z undoes, arrows move.
	scene.boards.erase("3")
	scene.level(3)
	var p3 = R.LEVELS[3]
	var kn: int = p3["codes"][R.next_square(p3, scene.a, -1)]
	check(kn > 0, "level 3 has an open code")
	scene.choose(kn)
	var letter: String = p3["answer"][kn]
	scene._unhandled_key_input(_key(letter))
	check(scene.a[kn] == letter, "letter key fills the chosen number")
	scene._unhandled_key_input(_key("Z", KEY_Z, true))
	check(scene.a[kn] == "", "ctrl+z undoes the keyed letter")
	scene.choose(kn)
	var before_sel: int = scene.selected
	scene._unhandled_key_input(_key("", KEY_RIGHT))
	check(scene.selected == R.step_code(p3, before_sel, 1), "right arrow moves to the next number")
	scene.choose(kn)
	var board_before: Array = scene.a.duplicate()
	scene._unhandled_key_input(_key(letter, -1, false, true))
	check(scene.a == board_before, "echo key events do not change the board")
	scene.choose(kn)
	scene.sheets.open_menu()
	await process_frame
	board_before = scene.a.duplicate()
	scene._unhandled_key_input(_key(letter))
	check(scene.a == board_before, "keys do nothing while a sheet is open")
	scene.sheets.close_sheets()

	# A wrong letter on a free number: the first hint press names it and writes nothing,
	# the second writes the right letter.
	scene.boards.erase("2")
	scene.level(2)
	var p2 = R.LEVELS[2]
	var wrong_code := 0
	for n in R.used_codes(p2):
		if not n in p2["givens"]:
			wrong_code = n
			break
	var bad := ""
	for ch in R.LETTERS:
		if not ch in p2["answer"]:
			bad = ch
			break
	check(wrong_code > 0 and bad != "", "level 2 has a free number and an unused letter")
	scene.choose(wrong_code)
	scene.put(bad)
	check(scene.a[wrong_code] == bad, "wrong letter placed for hint test")
	scene.hint()
	check(scene.a[wrong_code] == bad, "first hint press changes no letter")
	check(scene.lit_slot >= 0, "first hint press lights the word")
	check(scene.note.contains(str(wrong_code)), "the hint names the wrong number")
	scene.hint()
	check(scene.a[wrong_code] == p2["answer"][wrong_code], "second hint press replaces the wrong letter with the answer")

	scene.queue_free()
	await process_frame
	_clean()
	print("scene checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
