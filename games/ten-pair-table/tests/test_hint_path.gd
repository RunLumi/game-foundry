extends SceneTree
## Hints lead to a win, and a way back exists. Hints alone clear 40 boards spread over 1..12000
## through the real scene; a careless player reaches dead ends on 25 more, where Go back must land
## on a position with a proven line; the Advisor gives the same answer in slices and at once.
const R = preload("res://scripts/rules.gd")
const Advisor = preload("res://scripts/advisor.gd")
const SAVE := "user://ten_pair_v1.json"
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
		push_error("FAIL: hint path watchdog")
		_clean()
		print("test_hint_path: %d checks, %d failures" % [checks, failures + 1])
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 2) -> void:
	for i in n:
		await process_frame


func _fresh() -> Node:
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	return scene


## Plays the move the hint shows: the add, or the hinted pair. False when the hint shows nothing.
func _take_hint(scene: Node) -> bool:
	if scene.hint_add:
		scene.add_rows()
		return true
	if scene.hint_a >= 0:
		var a: int = scene.hint_a  # tapping clears the hint marks, so keep the pair first
		var b: int = scene.hint_b
		scene.tap_tile(a)
		scene.tap_tile(b)
		return true
	return false


func _replay_line(st: Dictionary, line: Array) -> Dictionary:
	var g := st
	for m in line:
		g = R.add_rows(g) if int(m[0]) < 0 else R.take(g, int(m[0]), int(m[1]))
		if g.is_empty():
			return {}
	return g


## Hints alone until the board is won. Returns "" on success, else the reason.
func _hints_only(scene: Node, n: int) -> String:
	scene.start_board(n)
	var steps := 0
	while not R.won(scene.st) and steps < 200:
		var cells_before: Array = (scene.st["cells"] as Array).duplicate()
		var moves_before: int = (scene.st["moves"] as Array).size()
		scene.hint()
		if str(scene.st["cells"]) != str(cells_before) or (scene.st["moves"] as Array).size() != moves_before:
			return "a hint changed board %d" % n
		if scene.can_go_back():
			return "hints alone were offered Go back on board %d (step %d)" % [n, steps]
		if scene.hint_line.is_empty():
			return "no proven line on board %d at step %d" % [n, steps]
		if not _take_hint(scene):
			return "the hint showed nothing on board %d at step %d" % [n, steps]
		steps += 1
	return "" if R.won(scene.st) else "board %d not cleared after %d steps" % [n, steps]


## After a hinted move, a move off the line, the next hint must still be legal.
func _after_leaving_line(scene: Node, n: int) -> String:
	scene.start_board(n)
	scene.hint()
	if scene.hint_line.is_empty():
		return ""
	var first: Array = scene.hint_line[0]
	var off: Array = []
	for p in R.legal_pairs(scene.st["cells"]):
		if p != first:
			off = p
			break
	if off.is_empty():
		return ""
	scene.tap_tile(off[0])
	scene.tap_tile(off[1])
	if scene.hint_line.size() > 0 and scene.hint_line[0] == off:
		return "a move off the line kept the line on board %d" % n
	scene.hint()
	var st: Dictionary = scene.st
	var legal: bool = (scene.hint_a >= 0 and R.can_pair(st["cells"], scene.hint_a, scene.hint_b)) \
		or (scene.hint_add and R.can_add(st)) or scene.can_go_back() or R.won(st) or scene.dead_end()
	return "" if legal else "the hint after leaving the line is not legal on board %d" % n


## Careless play to a dead end. Returns the number of moves played.
func _careless(scene: Node, n: int) -> int:
	scene.start_board(n)
	var k := 0
	while not R.won(scene.st) and not scene.dead_end() and k < 300:
		k += 1
		if k % 9 == 4 and R.can_add(scene.st):
			scene.add_rows()
			continue
		var pairs: Array = R.legal_pairs(scene.st["cells"])
		if pairs.is_empty():
			if R.can_add(scene.st):
				scene.add_rows()
				continue
			break
		var p: Array = pairs[pairs.size() - 1]
		scene.tap_tile(p[0])
		scene.tap_tile(p[1])
	return k


func _run() -> void:
	_clean()
	var scene := _fresh()
	await _settle(4)

	# 1. Hints alone clear 40 boards spread over 1..12000.
	var hint_boards := 0
	for i in 40:
		var n := 1 + int(i * 11999.0 / 39.0)
		var why := _hints_only(scene, n)
		expect(why == "", "hints alone clear the board: %s" % why)
		if why == "":
			hint_boards += 1
		# The same position asked twice gives the same line, and the scene shows that line.
		var st: Dictionary = R.deal(n)
		var a := Advisor.new()
		var b := Advisor.new()
		a.ask(st, true)
		b.ask(st, true)
		expect(a.found and a.line == b.line, "the same position gives the same line (board %d)" % n)
		scene.start_board(n)
		scene.hint()
		expect(scene.hint_line == a.line, "the hint shows the searched line (board %d)" % n)
		expect(scene.status_text().to_lower().find("impossible") < 0, "no impossible status on board %d" % n)
	expect(hint_boards == 40, "%d of 40 boards cleared by hints alone" % hint_boards)

	# 2. After leaving the line, the next hint is still legal.
	for i in 10:
		var why2 := _after_leaving_line(scene, 3 + i * 1100)
		expect(why2 == "", why2)

	# 3. Careless play to dead ends; Go back must land on a position with a proven line.
	var offered := 0
	for i in 25:
		var n := 5 + i * 479
		var moves := _careless(scene, n)
		expect(scene.status_text().to_lower().find("impossible") < 0, "no impossible status after careless play on board %d" % n)
		if R.won(scene.st):
			continue
		if not scene.can_go_back():
			scene.hint()  # a hint that may find nothing
			expect(scene.status_text().to_lower().find("impossible") < 0, "no impossible status after the hint on board %d" % n)
			continue
		offered += 1
		var before := (scene.st["moves"] as Array).size()
		var removed: int = scene.back_moves()
		expect(removed >= 1 and removed <= before, "back_moves is within the game (board %d: %d of %d)" % [n, removed, before])
		scene.go_back()
		var after := (scene.st["moves"] as Array).size()
		expect(before - after == removed, "back_moves matches the moves removed (board %d: %d vs %d)" % [n, before - after, removed])
		expect(not scene.hint_line.is_empty(), "Go back leaves a proven line (board %d)" % n)
		var g := _replay_line(scene.st, scene.hint_line)
		expect(not g.is_empty() and R.won(g), "replaying the line from the Go back position clears board %d (after %d careless moves)" % [n, moves])
		if after > 0:
			var mv := after
			scene.undo()
			expect((scene.st["moves"] as Array).size() == mv - 1, "undo still works after Go back (board %d)" % n)
	expect(offered >= 1, "coverage: %d careless boards offered Go back" % offered)
	print("coverage: hint boards %d, go back offers %d" % [hint_boards, offered])

	# 4. The Advisor alone: slices give the same answer as one run.
	for i in 25:
		var n := 5 + i * 479
		var st: Dictionary = R.deal(n)
		var slow := Advisor.new()
		slow.ask(st, false)
		var guard := 0
		while slow.busy and guard < 1000000:
			slow.work(200)
			guard += 1
		var fast := Advisor.new()
		fast.ask(st, true)
		expect(not slow.busy and slow.found == fast.found and slow.line == fast.line \
			and slow.back_to == fast.back_to and slow.back_line == fast.back_line,
			"sliced search matches one run on board %d" % n)

	_clean()
	print("test_hint_path: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
