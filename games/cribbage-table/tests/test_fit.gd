extends SceneTree
## Fit on the real scene at seven window sizes, Larger text off and on (QA U3, U5): a first launch and
## the deal, throw, mid, show and counted screens keep the page from scrolling, the status, disc, board,
## buttons and cards inside the window, buttons at least 44 px, hand cards 40 px and played cards 20 px
## wide, the table's groups apart (a lifted card may rise 12 px), piles clear of play and hand, tally
## rows on the table, each card of a row drawn above its left neighbour, disc text inside the disc.
## Eight played cards keep 20 px each. Sheets keep their buttons inside the window or a
## ScrollContainer that is.
const Display = preload("res://scripts/kit/display.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const SIZES := [Vector2i(320, 640), Vector2i(360, 592), Vector2i(375, 667), Vector2i(414, 896),
	Vector2i(430, 932), Vector2i(768, 1024), Vector2i(1024, 768)]
const TABLE_MODES := ["deal", "throw", "mid", "show", "counted"]
const SHEET_MODES := ["menu", "help", "last", "win", "language"]
const MIN_PX := 44.0
const HAND_MIN_PX := 40.0
const PLAY_MIN_PX := 20.0
const LIFT := 12.0
const LONG_COUNT := [0, 13, 26, 39, 1, 14, 27, 40]  # four aces and four twos: 12 points, eight cards
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(300.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: fit watchdog")
		quit(1))
	call_deferred("_run")


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _inside(r: Rect2, slack: float = 0.5) -> bool:
	var vis: Rect2 = root.get_visible_rect()
	return r.position.x >= -slack and r.position.y >= -slack and r.end.x <= vis.size.x + slack and r.end.y <= vis.size.y + slack


## Window pixels per canvas unit (the stretch mode scales the canvas).
func _window_scale() -> float:
	return minf(float(root.size.x) / root.get_visible_rect().size.x, float(root.size.y) / root.get_visible_rect().size.y)


func _label(b: Node) -> String:
	var t = b.get("text")
	return t if t is String and t != "" else str(b.get("accessibility_name"))


## The cards on the table, split by where they lie. The starter and the crib are a pile only while
## the hand is being thrown or pegged; the counted cards are "mid" like the played ones.
func _groups(scene: Node) -> Dictionary:
	var g := {"opp": [], "hand": [], "mid": [], "pile": []}
	var pegging: bool = scene.phase in ["discard", "peg"]
	for c in scene.faces:
		var f: Control = scene.faces[c]
		if not f.is_visible_in_tree():
			continue
		if c in scene.hands[1]:
			g["opp"].append(c)
		elif c in scene.hands[0]:
			g["hand"].append(c)
		elif pegging and (c == scene.starter or c in scene.crib):
			g["pile"].append(c)
		else:
			g["mid"].append(c)
	return g


## Global rects of cards. A lifted card is taken to rise 12 px, as the game lets it.
func _rects(scene: Node, cards: Array) -> Array:
	var out: Array = []
	for c in cards:
		var f: Control = scene.faces[c]
		var r := f.get_global_rect()
		if f.get("lifted") == true:
			r.position.y -= LIFT
			r.size.y += LIFT
		out.append(r)
	return out


## For each card in a row (drawn left to right), the width no later card covers.
func _visible_widths(scene: Node, cards: Array) -> Array:
	var out: Array = []
	for i in cards.size():
		var r: Rect2 = scene.faces[cards[i]].get_global_rect()
		var w := r.size.x
		for j in range(i + 1, cards.size()):
			var o: Rect2 = scene.faces[cards[j]].get_global_rect()
			if o.position.y < r.end.y and o.end.y > r.position.y and o.position.x > r.position.x:
				w = minf(w, o.position.x - r.position.x)
		out.append([cards[i], w])
	return out


func _check_row(scene: Node, where: String, cards: Array, min_px: float, what: String) -> void:
	for pair in _visible_widths(scene, cards):
		expect(pair[1] + 0.5 >= min_px, "%s: %s card %s shows %d px (at least %d)" % [where, what, scene.faces[pair[0]].accessibility_name, int(pair[1]), int(min_px)])


## In a row each card is drawn above its left neighbour, so the rank in its top-left corner is never
## covered. Cards share one parent: the higher z is on top, and at equal z the later sibling.
func _check_stacking(scene: Node, where: String, cards: Array, what: String) -> void:
	var faces: Array = cards.map(func(c: int) -> Control: return scene.faces[c])
	faces.sort_custom(func(a: Control, b: Control) -> bool: return a.position.x < b.position.x)
	for i in range(1, faces.size()):
		var a: Control = faces[i - 1]
		var b: Control = faces[i]
		var above: bool = b.z_index > a.z_index or (b.z_index == a.z_index and b.get_index() > a.get_index())
		expect(above, "%s: %s card %s is drawn above its left neighbour %s" % [where, what, b.accessibility_name, a.accessibility_name])


## Launch and table screens: page, status, disc, board, buttons, cards, overlaps, tally, disc text.
func _check_table(scene: Node, where: String) -> void:
	expect(scene.page.get_combined_minimum_size().y + scene.PAGE_TOP + scene.PAGE_BOTTOM <= scene.scroll.size.y + 0.5,
		"%s: the page does not scroll" % where)
	expect(_inside(scene.hud.status.get_global_rect()), "%s: the status line is inside the window" % where)
	expect(_inside(scene.disc.get_global_rect()), "%s: the disc is inside the window" % where)
	expect(_inside(scene.board.get_global_rect()), "%s: the board is inside the window" % where)
	var scale := _window_scale()
	for c in scene.find_children("*", "BaseButton", true, false):
		var b := c as BaseButton
		if not b.is_visible_in_tree() or scene.sheet_layer.is_ancestor_of(b):
			continue
		expect(_inside(b.get_global_rect()), "%s: \"%s\" is inside the window" % [where, _label(b)])
		# Cards are checked by their visible width; only real buttons need the 44 px target.
		if b.get_script() == CardFace or b.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		var s := b.size * scale
		expect(s.x + 0.5 >= MIN_PX and s.y + 0.5 >= MIN_PX, "%s: \"%s\" is at least 44 px (%dx%d window px, scale %.2f)" % [where, _label(b), int(s.x), int(s.y), scale])
	var g := _groups(scene)
	for key in ["opp", "hand", "mid", "pile"]:
		for c in g[key]:
			expect(_inside(scene.faces[c].get_global_rect(), 1.0), "%s: %s card %s is inside the window" % [where, key, scene.faces[c].accessibility_name])
	_check_row(scene, where, g["hand"], HAND_MIN_PX, "hand")
	_check_row(scene, where, g["mid"], PLAY_MIN_PX, "played")
	for key in ["opp", "hand", "mid"]:
		_check_stacking(scene, where, g[key], key)
	_check_overlaps(scene, where, g)
	_check_tally(scene, where, g)
	_check_disc_text(scene, where)


func _check_overlaps(scene: Node, where: String, g: Dictionary) -> void:
	var sets := {"opp": _rects(scene, g["opp"]), "hand": _rects(scene, g["hand"]), "mid": _rects(scene, g["mid"]),
		"pile": _rects(scene, g["pile"]), "disc": [scene.disc.get_global_rect()]}
	if (scene.crib_spot as Control).is_visible_in_tree():
		(sets["pile"] as Array).append(scene.crib_spot.get_global_rect())
	var pairs := [["opp", "mid"], ["opp", "hand"], ["mid", "hand"], ["opp", "pile"], ["pile", "mid"], ["pile", "hand"],
		["disc", "opp"], ["disc", "mid"], ["disc", "hand"], ["disc", "pile"]]
	for p in pairs:
		var clash := ""
		for a in sets[p[0]]:
			for b in sets[p[1]]:
				if clash == "" and (a as Rect2).grow(-0.5).intersects((b as Rect2).grow(-0.5)):
					clash = "%s / %s" % [str(a), str(b)]
		expect(clash == "", "%s: %s and %s do not overlap (%s)" % [where, p[0], p[1], clash])


func _check_tally(scene: Node, where: String, g: Dictionary) -> void:
	var table_r: Rect2 = scene.table.get_global_rect()
	var cards: Array = []
	for key in g:
		cards.append_array(_rects(scene, g[key]))
	for i in scene.hud.tally_rows.size():
		var row: Control = scene.hud.tally_rows[i]["row"]
		if not row.is_visible_in_tree():
			continue
		var r := row.get_global_rect()
		expect(_inside(r) and table_r.grow(0.5).encloses(r), "%s: tally row %d lies on the table and in the window" % [where, i + 1])
		for cr in cards:
			expect(not r.grow(-0.5).intersects((cr as Rect2).grow(-0.5)), "%s: tally row %d does not overlap a card" % [where, i + 1])


func _check_disc_text(scene: Node, where: String) -> void:
	var disc_w: float = scene.disc.size.x
	for lab in [scene.disc_top, scene.disc_num]:
		if lab.text == "" or not lab.is_visible_in_tree():
			continue
		var font: Font = lab.get_theme_font("font")
		var fs: int = lab.get_theme_font_size("font_size")
		var w := font.get_string_size(lab.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		expect(w <= disc_w, "%s: disc text \"%s\" fits the disc (%d of %d)" % [where, lab.text, int(w), int(disc_w)])


## A first launch: a fresh game with no saved progress.
func _check_launch() -> void:
	for large in [false, true]:
		Display.set_large_text(large)
		for size in SIZES:
			Display.clear_saved()
			root.size = size
			var scene: Node = load("res://scenes/main.tscn").instantiate()
			root.add_child(scene)
			await _settle(10)
			var where := "launch %dx%d %s" % [size.x, size.y, "large" if large else "normal"]
			_check_table(scene, where)
			var g := _groups(scene)
			expect(scene.hands[0].size() == 6 and g["hand"].size() == 6, "%s: all six hand cards are visible (%d)" % [where, g["hand"].size()])
			var status_top: float = scene.hud.status.get_global_rect().position.y
			for r in _rects(scene, g["hand"]):
				expect(r.end.y <= status_top + 0.5, "%s: the hand lies above the status line" % where)
			_drop_bindings(scene)
			scene.queue_free()
			await _settle(2)
	Display.set_large_text(false)
	Display.clear_saved()


## The safe area binds viewport signals to controls the test frees; the game never frees its scene.
func _drop_bindings(scene: Node) -> void:
	for conn in root.size_changed.get_connections():
		var cb: Callable = conn["callable"]
		for arg in cb.get_bound_arguments():
			if arg is Node and (arg == scene or scene.is_ancestor_of(arg)):
				root.size_changed.disconnect(cb)
				break


## A pegging count of eight cards: each one must still show 20 px.
func _check_long_count(scene: Node, where: String) -> void:
	scene.sheets.close_sheets()
	scene.hands = [[], []]
	scene.kept = [[], []]
	scene.crib = []
	scene.starter = 51
	scene.done = []  # the screen before may have left cards here that are in this count too
	scene.seq = LONG_COUNT.duplicate()
	scene.total = 12
	scene.held = []
	scene.selected = []
	scene.passed = [false, false]
	scene.last = 0
	scene.turn = 0
	scene.phase = "peg"
	scene.render()
	await _settle(3)
	var tag := where + " long count"
	var shown := LONG_COUNT.all(func(c: int) -> bool: return scene.faces.has(c) and scene.faces[c].is_visible_in_tree())
	expect(shown, "%s: all eight played cards are visible" % tag)
	_check_row(scene, tag, LONG_COUNT, PLAY_MIN_PX, "played")
	_check_stacking(scene, tag, LONG_COUNT, "played")
	_check_overlaps(scene, tag, _groups(scene))


## A screen with a sheet: its buttons lie inside the window or inside a ScrollContainer that does.
func _check_sheet(scene: Node, where: String) -> void:
	expect(scene.sheets.is_open(), "%s: the sheet is open" % where)
	var buttons := 0
	for c in scene.sheet_layer.find_children("*", "Button", true, false):
		var b := c as Button
		if not b.is_visible_in_tree():
			continue
		buttons += 1
		var r := b.get_global_rect()
		var ok := _inside(r)
		var sc: ScrollContainer = null
		var p: Node = b.get_parent()
		while p != null and sc == null:
			if p is ScrollContainer:
				sc = p
			p = p.get_parent()
		if not ok and sc != null:
			ok = _inside(sc.get_global_rect())
		expect(ok, "%s: sheet button \"%s\" is inside the window or its scroll area" % [where, _label(b)])
	expect(buttons >= 1, "%s: the sheet has buttons (%d)" % [where, buttons])


func _run() -> void:
	for p in ["user://playtest_v1.json", "user://playtest_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	await _check_launch()
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(4)
	scene.reduced_motion = true  # cards are placed at once, not gliding
	scene.motion.reduced_motion = true
	scene.instant = true
	for large in [false, true]:
		Display.set_large_text(large)
		for size in SIZES:
			root.size = size
			await _settle(3)
			for mode in TABLE_MODES:
				scene.qa_mode(mode)
				await _settle(3)
				Display.apply(scene)
				await _settle(2)
				_check_table(scene, "%dx%d %s %s" % [size.x, size.y, "large" if large else "normal", mode])
			await _check_long_count(scene, "%dx%d %s" % [size.x, size.y, "large" if large else "normal"])
			for mode in SHEET_MODES:
				scene.qa_mode(mode)
				await _settle(3)
				Display.apply(scene)
				await _settle(3)
				_check_sheet(scene, "%dx%d %s %s" % [size.x, size.y, "large" if large else "normal", mode])
	scene.sheets.close_sheets()
	Display.set_large_text(false)
	Display.clear_saved()
	_drop_bindings(scene)
	scene.queue_free()
	await _settle(2)
	Display.clear_saved()
	print("test_fit checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
