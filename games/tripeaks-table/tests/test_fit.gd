extends SceneTree
## Fit on the real scene at six window sizes, Larger text off and on, for the TriPeaks and Golf
## states that carry the most: every visible button and card, the status line and the board lie
## inside the window; the page does not scroll; header and action buttons, and open cards at window
## scale 1 or more, are at least 44 px; in Golf no two columns overlap, the fit marks stay clear of the
## pile card, and tableau cards never overlap the stock, the pile, the marks or Go back.
const Display = preload("res://scripts/kit/display.gd")
const G = preload("res://scripts/golf_rules.gd")
const SIZES := [Vector2i(360, 592), Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932),
	Vector2i(768, 1024), Vector2i(1024, 768)]
const MODES := ["mid", "stuck", "daily", "golf", "golf_start", "golf_stuck", "golf_win"]
const MIN_PX := 44.0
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
	var watchdog := create_timer(200.0)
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
				await _settle(3)
				scene.sheets.close_sheets()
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
	var board = scene.board
	var golf: bool = scene.game_id == "golf"
	var tag_state := "%s %s" % [where, "golf" if golf else "tripeaks"]
	expect(inside.call(scene.status.get_global_rect()), "%s: the status line is inside the window" % tag_state)
	expect(inside.call(board.root.get_global_rect()), "%s: the board is inside the window" % tag_state)
	expect(scene.page.get_combined_minimum_size().y <= scene.scroll.size.y + 0.5, "%s: the page does not scroll" % tag_state)
	# Every visible button and card, outside the sheets.
	for c in scene.find_children("*", "BaseButton", true, false):
		var b := c as BaseButton
		if not b.is_visible_in_tree() or scene.sheet_layer.is_ancestor_of(b):
			continue
		expect(inside.call(b.get_global_rect()), "%s: \"%s\" is inside the window" % [tag_state, _label(b)])
	# Header and action buttons are at least 44 screen px.
	var touch: Array = [scene.help_btn, scene.menu_btn, scene.undo_btn, scene.hint_btn]
	if scene.key_btn.is_visible_in_tree():
		touch.append(scene.key_btn)
	if board.back_btn.is_visible_in_tree():
		touch.append(board.back_btn)
	for b in touch:
		var s: Vector2 = (b as Control).size * scale
		expect(s.x + 0.5 >= MIN_PX and s.y + 0.5 >= MIN_PX, "%s: \"%s\" is at least 44 px (%dx%d)" % [tag_state, _label(b), int(s.x), int(s.y)])
	# Open cards at window scale 1 or more are at least 44 px wide.
	var cards: Array = []
	var tab_ids: Array = scene.st["tab"]
	for c in tab_ids:
		if c != -1 and scene.faces.has(c) and (scene.faces[c] as Control).is_visible_in_tree():
			cards.append(scene.faces[c])
	if not scene.st["waste"].is_empty():
		var top: int = scene.st["waste"].back()
		cards.append(scene.faces[top])
	if scale >= 1.0:
		for f in cards:
			if not (f as Control).face_down:
				expect((f as Control).size.x * scale + 0.5 >= MIN_PX, "%s: an open card is at least 44 px wide (%d)" % [tag_state, int((f as Control).size.x * scale)])
	if not golf:
		return
	_check_golf(scene, tag_state, inside, cards)


func _check_golf(scene: Node, tag_state: String, inside: Callable, cards: Array) -> void:
	var board = scene.board
	var cw: float = board.cw
	# Columns: side by side, no overlap of the cards, nor of their stripes.
	var x_prev := -INF
	for c in G.COLS:
		var x: float = board.pos(c).x
		expect(x >= x_prev + cw - 0.5 or c == 0, "%s: column %d does not overlap the one before" % [tag_state, c])
		x_prev = x
	var stripes: Array = board.green.columns
	for c in range(stripes.size() - 1):
		expect(stripes[c].end.x <= stripes[c + 1].position.x + 0.5, "%s: column stripes %d and %d do not overlap" % [tag_state, c, c + 1])
	# Tableau cards: [column, rect]. The pile card sits on the pile slot by design, so it is not one.
	var rects: Array = []
	var tab: Array = scene.st["tab"]
	for i in tab.size():
		var c: int = tab[i]
		if c == -1 or not scene.faces.has(c):
			continue
		var f := scene.faces[c] as Control
		if f.is_visible_in_tree():
			rects.append([i % G.COLS, f.get_global_rect()])
	# Cards of different columns never overlap.
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			if rects[i][0] != rects[j][0]:
				expect(not rects[i][1].grow(-0.5).intersects(rects[j][1].grow(-0.5)), "%s: cards in columns %d and %d do not overlap" % [tag_state, rects[i][0], rects[j][0]])
	# Tableau cards never overlap the stock, the pile, the marks or Go back.
	var others: Array = [["stock", board.stock_btn], ["pile", board.pile_btn]]
	if board.fits.is_visible_in_tree():
		others.append(["the fit marks", board.fits])
	if board.back_btn.is_visible_in_tree():
		others.append(["Go back", board.back_btn])
	for pair in rects:
		var r: Rect2 = pair[1]
		for o in others:
			var orect: Rect2 = (o[1] as Control).get_global_rect()
			expect(not r.grow(-0.5).intersects(orect.grow(-0.5)), "%s: a tableau card does not overlap %s" % [tag_state, o[0]])
	# The fit marks stay clear of the pile card.
	if board.fits.is_visible_in_tree():
		expect(not board.fits.get_global_rect().grow(-0.5).intersects(board.pile_btn.get_global_rect().grow(-0.5)), "%s: the fit marks do not overlap the pile card" % tag_state)
	expect(inside.call(board.fits.get_global_rect()) or not board.fits.is_visible_in_tree(), "%s: the fit marks are inside the window" % tag_state)


func _label(b: Node) -> String:
	var t = b.get("text")
	if t is String and t != "":
		return t
	return str(b.get("accessibility_name"))
