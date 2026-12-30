extends SceneTree
## Undo and redo under random play: 30 boards, a seeded generator playing pairs, adds, hints, refused
## taps and Go back when offered. After every move the state equals the replay of its moves, undo
## gives the state before the move, and redoing the move gives the same cells again. At the end, undo
## all the way gives the dealt board.
const R = preload("res://scripts/rules.gd")
const SAVE := "user://ten_pair_v1.json"
const BOARDS := 30
const ACTIONS := 60
var checks := 0
var failures := 0
var moves_checked := 0
var rng := RandomNumberGenerator.new()


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(100.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: undo stress watchdog")
		_clean()
		print("test_undo_stress: %d checks, %d failures" % [checks, failures + 1])
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _tap_move(scene: Node, m: Array) -> void:
	if int(m[0]) < 0:
		scene.add_rows()
	else:
		scene.tap_tile(int(m[0]))
		scene.tap_tile(int(m[1]))


## Checks the rules after a move that changed the moves list.
func _after_move(scene: Node, number: int) -> void:
	moves_checked += 1
	var moves: Array = (scene.st["moves"] as Array).duplicate(true)
	var cells: Array = (scene.st["cells"] as Array).duplicate()
	var replayed: Dictionary = R.replay(number, moves)
	expect(not replayed.is_empty() and replayed["cells"] == cells, "the cells are the replay of the moves (board %d, %d moves)" % [number, moves.size()])
	if moves.is_empty():
		return
	scene.undo()
	var back: Array = R.replay(number, moves.slice(0, moves.size() - 1))["cells"]
	expect(scene.st["cells"] == back and (scene.st["moves"] as Array).size() == moves.size() - 1, "undo gives the position before the last move (board %d)" % number)
	_tap_move(scene, moves.back())
	expect(scene.st["cells"] == cells and (scene.st["moves"] as Array) == moves, "redo by replaying the move gives the same cells (board %d)" % number)


func _act(scene: Node) -> bool:
	if scene.sel >= 0:
		scene.tap_tile(scene.sel)
	var st: Dictionary = scene.st
	var roll := rng.randf()
	var before: String = str(st["moves"])
	if scene.can_go_back() and roll < 0.25:
		scene.go_back()
	elif roll < 0.35 and R.can_add(st):
		scene.add_rows()
	elif roll < 0.45:
		# A refused tap: two tiles that do not clear. Nothing may change.
		var cells: Array = st["cells"]
		var a := rng.randi_range(0, cells.size() - 1)
		var b := rng.randi_range(0, cells.size() - 1)
		if cells[a] != 0 and cells[b] != 0 and not R.can_pair(cells, mini(a, b), maxi(a, b)) and a != b:
			var before_cells: Array = cells.duplicate()
			scene.tap_tile(a)
			scene.tap_tile(b)
			expect(scene.st["cells"] == before_cells, "a refused tap changes nothing")
			scene.tap_tile(b)
	elif roll < 0.6:
		scene.hint()
		if scene.hint_add:
			scene.add_rows()
		elif scene.hint_a >= 0:
			var a: int = scene.hint_a  # tapping clears the hint marks, so keep the pair first
			var b: int = scene.hint_b
			scene.tap_tile(a)
			scene.tap_tile(b)
	else:
		var pairs: Array = R.legal_pairs(st["cells"])
		if not pairs.is_empty():
			var p: Array = pairs[rng.randi_range(0, pairs.size() - 1)]
			scene.tap_tile(p[0])
			scene.tap_tile(p[1])
	return str((scene.st["moves"] as Array)) != before


func _run() -> void:
	_clean()
	rng.seed = 20261230
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(4)
	for i in BOARDS:
		var number := 3 + i * 400
		scene.start_board(number)
		var dealt: Array = (R.deal(number)["cells"] as Array).duplicate()
		for k in ACTIONS:
			if R.won(scene.st) or (scene.dead_end() and not scene.can_go_back()):
				break
			if _act(scene):
				_after_move(scene, number)
			if not is_instance_valid(scene):
				break
		var guard := 0
		while scene.can_undo() and guard < 1000:
			scene.undo()
			guard += 1
		expect(scene.st["cells"] == dealt and (scene.st["moves"] as Array).is_empty(), "undo all the way gives the dealt board %d" % number)
	expect(moves_checked > 300, "coverage: %d moves checked" % moves_checked)
	scene.queue_free()
	await _settle(2)
	_clean()
	print("test_undo_stress: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
