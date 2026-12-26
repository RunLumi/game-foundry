extends SceneTree
## Fit on the real scene at six window sizes, with Larger text off and on, in the screens that carry
## the most: an All Fives and a Block table, the Mexican Train at the start, with a choice, and with
## four players. Every visible button, the status line and the board lie inside the window; every
## text button and every lit train row is at least 44 screen px high; the page does not scroll; in
## Mexican Train no train row overlaps another row, the boneyard bar or a hand tile (raised tiles are
## compared at their unraised place); hand tiles are inside the window and at least 34 px wide when
## you hold 14 or fewer.
const Display = preload("res://scripts/kit/display.gd")
const Tile = preload("res://scripts/domino_tile.gd")
const SIZES := [Vector2i(360, 592), Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932),
	Vector2i(768, 1024), Vector2i(1024, 768)]
const MODES := ["mid", "fives", "fives_pick", "train_start", "train_pick", "train4", "block"]
const MIN_PX := 44.0
const MIN_TILE_PX := 34.0
const RAISE := 14.0
var checks := 0
var failures := 0
var reported: Dictionary = {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if not reported.has(message):
			reported[message] = true
			push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(400.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: fit watchdog")
		quit(1))
	call_deferred("_run")


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	Display.clear_saved()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(4)
	for large in [false, true]:
		Display.set_large_text(large)
		for size in SIZES:
			root.size = size
			await _settle(3)
			for mode in MODES:
				scene.sheets.close_sheets()
				scene.qa_mode(mode)
				Display.apply(scene)
				await _settle(3)
				_check(scene, "%dx%d %s %s" % [size.x, size.y, "large" if large else "normal", mode])
	Display.set_large_text(false)
	Display.clear_saved()
	scene.queue_free()
	await _settle(2)
	print("test_fit: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check(scene: Node, where: String) -> void:
	var vis: Rect2 = scene.get_viewport().get_visible_rect()
	var win := Vector2(root.size)
	var scale := minf(win.x / vis.size.x, win.y / vis.size.y)
	var inside := func(r: Rect2) -> bool:
		return r.position.x >= -0.5 and r.position.y >= -0.5 and r.end.x <= vis.size.x + 0.5 and r.end.y <= vis.size.y + 0.5
	var on: bool = scene.is_train()
	var train_board = scene.train.board
	var rows: Array = []
	var hand_tiles: Array = []
	var hand_n := 0
	if on:
		hand_n = (scene.train.st["hands"][0] as Array).size()
		for r in train_board.rows:
			if r.is_visible_in_tree():
				rows.append(r)
		for t in train_board.tiles:
			var d: Tile = train_board.tiles[t]
			if d.is_visible_in_tree() and t in scene.train.st["hands"][0]:
				hand_tiles.append(d)
	else:
		hand_n = (scene.st["hands"][0] as Array).size()
		for t in scene.board.tiles:
			var d: Tile = scene.board.tiles[t]
			if d.is_visible_in_tree() and t in scene.st["hands"][0]:
				hand_tiles.append(d)
	var active_root: Control = train_board.root if on else scene.board.root
	expect(inside.call(scene.status.get_global_rect()), "%s: the status line is inside the window" % where)
	expect(inside.call(active_root.get_global_rect()), "%s: the table is inside the window" % where)
	expect(scene.page.get_combined_minimum_size().y <= scene.scroll.size.y + 0.5, "%s: the page fits without scrolling" % where)
	var skip: Array = hand_tiles.duplicate()
	for r in rows:
		skip.append(r)
	for c in scene.find_children("*", "BaseButton", true, false):
		var b := c as BaseButton
		if not b.is_visible_in_tree() or scene.sheet_layer.is_ancestor_of(b) or skip.has(b):
			continue
		var r := b.get_global_rect()
		var tag := "%s: button \"%s\"" % [where, b.text if b.text != "" else b.accessibility_name]
		expect(inside.call(r), "%s is inside the window" % tag)
		if b.text != "":
			expect(b.size.y * scale + 0.5 >= MIN_PX and b.size.x * scale + 0.5 >= MIN_PX, "%s is at least 44 px (%dx%d)" % [tag, int(b.size.x * scale), int(b.size.y * scale)])
	for d in hand_tiles:
		var r: Rect2 = d.get_global_rect()
		expect(inside.call(r), "%s: a hand tile is inside the window" % where)
		if hand_n <= 14:
			expect(d.size.x * scale + 0.5 >= MIN_TILE_PX, "%s: hand tiles are at least 34 px wide (%d)" % [where, int(d.size.x * scale)])
	if not on:
		return
	for r in rows:
		if r.lit:
			expect(r.size.y * scale + 0.5 >= MIN_PX, "%s: a lit train row is at least 44 px high (%d)" % [where, int(r.size.y * scale)])
		expect(inside.call(r.get_global_rect()), "%s: a train row is inside the window" % where)
	var bar: Array = [train_board.yard, train_board.yard_count, train_board.sort_btn, train_board.chip]
	var names := ["boneyard", "boneyard count", "sort button", "pip chip"]
	for i in rows.size():
		var ra: Rect2 = rows[i].get_global_rect().grow(-0.5)
		for j in range(i + 1, rows.size()):
			expect(not ra.intersects(rows[j].get_global_rect().grow(-0.5)), "%s: train rows %d and %d do not overlap" % [where, i, j])
		for k in bar.size():
			if bar[k] != null and bar[k].is_visible_in_tree():
				expect(not ra.intersects(bar[k].get_global_rect().grow(-0.5)), "%s: a train row does not overlap the %s" % [where, names[k]])
		for d in hand_tiles:
			var hr: Rect2 = d.get_global_rect()
			hr.position.y += RAISE * scale  # the tile at rest, not lifted by its choice
			expect(not ra.intersects(hr.grow(-0.5)), "%s: a train row does not overlap a hand tile" % where)
