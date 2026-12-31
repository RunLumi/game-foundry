extends SceneTree
## Expert in the real scene: the set tray and the number pad, the 45 ruler under a finger, hints
## that cross numbers out, undo of all of it, saving and coming back, finished cages, the solved
## table, and the wood (two cages that touch are never cut from the same veneer).
const R = preload("res://scripts/rules.gd")
const M = preload("res://scripts/modes.gd")
const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Wood = preload("res://scripts/wood.gd")
const Ruler = preload("res://scripts/ruler.gd")
const SAVE := "user://killer_sudoku_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(100.0).timeout.connect(func() -> void:
		push_error("FAIL: watchdog")
		quit(1))
	call_deferred("_run")


func _open() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 5:
		await process_frame
	return scene


func _again(scene: Node) -> Node:
	scene.persist()
	scene.queue_free()
	await process_frame
	return await _open()


func _mouse(board: Control, cell: int, down: bool, move: bool = false) -> void:
	var at: Vector2 = board.cell_rect(cell).get_center()
	if move:
		var m := InputEventMouseMotion.new()
		m.position = at
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		board._gui_input(m)
		return
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = down
	b.position = at
	board._gui_input(b)


func _run() -> void:
	root.size = Vector2i(414, 896)
	_wood()
	_arithmetic()
	var scene := await _open()
	scene.open_mode("expert")
	expect(scene.mode == "expert" and scene.filled() == 0 and scene.p["book"] == "expert", "one tap opens an empty Expert board")
	expect(scene.status.text == M.TIPS["expert"][0], "its first line says that nothing is given")
	await _tray(scene)
	_ruler(scene)
	scene = await _hints(scene)
	_review(scene)
	await _finish(scene)
	print("test_expert_play: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _tray(scene: Node) -> void:
	var cell := range(81).filter(func(i: int) -> bool: return M.sets(scene.p, scene.vals, scene.p["cage"][i]).size() >= 3)[0] as int
	var k := int(scene.p["cage"][cell])
	scene.select(cell)
	var sets := M.sets(scene.p, scene.vals, k)
	expect(scene.tray.row.get_child_count() == sets.size(), "every set is on the tray")
	for b in scene.tray.row.get_children():
		expect(b.custom_minimum_size.x >= 44.0 and b.custom_minimum_size.y >= 44.0 and b.accessibility_name.begins_with("Set "), "a set is a button with a name")
	(scene.tray.row.get_child(0) as Button).pressed.emit()
	expect(scene.struck[k] == [sets[0]] and scene.can_undo(), "a tap crosses a set out")
	expect((scene.tray.row.get_child(0) as Button).accessibility_name.contains("crossed out"), "a screen reader hears it")
	var left := 0
	for m in sets.slice(1):
		left |= m
	expect(scene.in_play() == left, "the pad knows which numbers are still in play")
	for d in range(1, 10):
		expect((scene.keys[d - 1].mark == "out") == (left & R.bit(d) == 0) and not scene.keys[d - 1].disabled, "key %d shows it and still works" % d)
	scene.undo()
	expect(scene.struck[k] == [], "undo brings the set back")
	scene.redo()
	expect(scene.struck[k] == [sets[0]], "redo crosses it out again")
	for m in sets.slice(1):
		scene.strike_set(m)
	expect(scene.in_play() == R.FULL, "with every set crossed out the pad marks nothing")
	for _i in sets.size() - 1:
		scene.undo()
	expect(scene.struck[k] == [sets[0]], "and undo steps back one set at a time")


func _ruler(scene: Node) -> void:
	_mouse(scene.board, 9, true)
	_mouse(scene.board, 10, false, true)
	expect(scene.measure.is_empty(), "a small slip of the finger measures nothing")
	_mouse(scene.board, 16, false, true)
	expect(scene.measure.get("cells", []) == range(9, 18), "drawing along a row measures that row")
	expect(scene.status.text == scene.measure["text"] and scene.status.text.contains("="), "the status line shows the sum")
	_mouse(scene.board, 16, false)
	expect(not scene.measure.is_empty(), "it stays when the finger lifts")
	_mouse(scene.board, 40, true)
	expect(scene.measure.is_empty() and scene.sel == 40, "the next tap puts it away")
	_mouse(scene.board, 40, false)


func _hints(scene: Node) -> Node:
	var guard := 0
	while not scene.hint.has("drop") and guard < 300:
		guard += 1
		scene.give_hint()
	expect(scene.hint.has("drop") and scene.why_text != "", "a hint can cross numbers out, with a reason")
	var drop: Dictionary = scene.hint["drop"]
	var c: int = drop.keys()[0]
	var note := int(scene.notes[c])
	scene.give_hint()
	expect(int(scene.ruled[c]) & int(drop[c]) == int(drop[c]) and int(scene.notes[c]) & int(drop[c]) == 0, "the second tap takes them out and pencils in the rest")
	expect(int(scene.notes[c]) & R.bit(int(scene.p["solution"][c])) != 0, "the answer stays among the notes")
	scene.undo()
	expect(int(scene.ruled[c]) & int(drop[c]) == 0 and int(scene.notes[c]) == note, "one undo takes both back")
	scene.redo()
	expect(int(scene.ruled[c]) & int(drop[c]) == int(drop[c]), "redo repeats both")
	var before := [scene.vals.duplicate(), scene.notes.duplicate(), scene.ruled.duplicate(), scene.struck.duplicate(true), scene.board_no]
	scene = await _again(scene)
	expect([scene.vals, scene.notes, scene.ruled, scene.struck, scene.board_no] == before and scene.mode == "expert", "closing the game keeps numbers, notes, crossed sets and crossed numbers")
	scene.undo()
	expect(int(scene.ruled[c]) & int(drop[c]) == 0, "undo still works after a restart")
	scene.redo()
	scene.set_mode("cages")
	scene.set_mode("expert")
	expect([scene.vals, scene.notes, scene.ruled, scene.struck, scene.board_no] == before, "another book in between changes nothing")
	return scene


## What an independent review found wrong before release.
func _review(scene: Node) -> void:
	scene.hint = {}
	while scene.hint.is_empty():
		scene.give_hint()
	var away := range(81).filter(func(i: int) -> bool: return i != int(scene.hint["cell"]) and int(scene.vals[i]) == 0 and M.sets(scene.p, scene.vals, scene.p["cage"][i]).size() > 0)[0] as int
	scene.select(away)
	expect(scene.hint.is_empty() and scene.tray.visible, "looking at another square puts the hint away and shows its sets")
	# A cross-out keeps the numbers the player already removed.
	for _i in 60:
		scene.give_hint()
		if scene.hint.has("drop"):
			break
	expect(scene.hint.has("drop"), "a hint that crosses out")
	var c: int = scene.hint["drop"].keys()[0]
	var left: int = M.candidates(scene.p, scene.vals, scene.ruled)[c] & ~int(scene.hint["drop"][c])
	var mine: int = R.bit(R.digits_of(left)[0])
	scene.notes[c] = mine
	scene.give_hint()
	expect(int(scene.notes[c]) == mine, "a hint never pencils in what the player took out")
	# Undo of a crossed set goes to its cage.
	scene.select(away)
	var k := int(scene.p["cage"][away])
	scene.strike_set(M.sets(scene.p, scene.vals, k)[0])
	scene.select(range(81).filter(func(i: int) -> bool: return int(scene.p["cage"][i]) != k)[0])
	scene.undo()
	expect(int(scene.p["cage"][scene.sel]) == k, "undo shows the cage whose set came back")
	expect(scene._unpack([[[90, 1, 0]], [[190, 5, 0]], [[-3, 1, 1]], [[999, 1, 1]], [[80, 5, 0]]]).size() == 1, "undo entries that stand for nothing are dropped")
	# After 300 no board is an old one again.
	var seen := {}
	for n in [14, 314, 614, 914, 1214, 1514, 1814, 4514]:
		var p := M.puzzle("expert", n)
		seen[str(p["cage"]) + str(p["solution"])] = true
	expect(seen.size() == 8, "a later board is never a copy")


func _finish(scene: Node) -> void:
	expect(scene.oiled.keys().all(func(k: int) -> bool: return R.cage_cells(scene.p)[k].all(func(c: int) -> bool: return int(scene.vals[c]) != 0)), "only full cages are polished")
	var guard := 0
	while not scene.is_done() and guard < 900:
		guard += 1
		scene.give_hint()
	expect(scene.is_done(), "hints alone finish an Expert board in the game")
	expect(scene.oiled.size() == R.cage_count(scene.p) and scene.solved.has(1), "every cage is polished and the board counts")
	for i in 4:
		await process_frame
	expect(scene.sheet_layer.get_child_count() > 0, "the solved sheet comes up")
	scene.next_board()
	expect(scene.board_no == 2 and scene.filled() == 0 and scene.oiled.is_empty(), "the next board starts clean")
	scene.goto_board(300, "expert")
	expect(scene.board_no == 300, "the last board opens")
	scene.next_board()
	expect(scene.board_no == 301 and R.singletons(scene.p) == 0, "and play goes on after it")
	scene.queue_free()


func _wood() -> void:
	for mode in ["expert", "cages", "ops"]:
		for n in range(1, 61):
			var p := M.puzzle(mode, n)
			var cuts := Wood.cut(p)
			var clash := false
			for i in 81:
				for j in R.neighbours(i):
					var a := int(p["cage"][i])
					var b := int(p["cage"][j])
					clash = clash or (a != b and cuts[a]["wood"] == cuts[b]["wood"])
			expect(not clash, "%s %d: touching cages are cut from different woods" % [mode, n])
	# Ink, pen and red against the darkest pixel of every veneer.
	for wood in P.WOODS:
		var img: Image = (load("res://assets/wood/%s.webp" % wood) as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		var worst := 99.0
		for y in range(0, img.get_height(), 5):
			for x in range(0, img.get_width(), 5):
				worst = minf(worst, minf(Look.contrast(img.get_pixel(x, y), P.PEN), Look.contrast(img.get_pixel(x, y), P.INK)))
		expect(worst >= 4.5, "numbers read on %s (%.2f:1)" % [wood, worst])
	expect(Look.contrast(P.RED, P.CELL) >= 4.5 and Look.contrast(P.RED, P.RED_TINT) >= 4.5 and Look.contrast(P.PEN, P.HILITE) >= 4.5, "and on the plain squares")


func _arithmetic() -> void:
	for n in [3, 120, 288]:
		var p := M.puzzle("expert", n)
		var vals: Array = p["solution"].duplicate()
		for i in range(0, 81, 2):
			vals[i] = 0
		for units in [[0], [4], [9], [15], [18], [22], [26], [0, 1], [12, 13, 14], range(9)]:
			var m := Ruler.measure(p, vals, units)
			var real := 0
			for c in m["lit"]:
				real += int(p["solution"][c])
			expect(int(m["sum"]) == real and m["text"].ends_with("= %d" % real), "board %d %s: the ruler's sum is true" % [n, units])
	expect(Ruler.units_between(0, 8) == [0] and Ruler.units_between(0, 72) == [9] and Ruler.units_between(0, 20) == [18] and Ruler.units_between(0, 17) == [0, 1], "a finger picks rows, columns and boxes")
