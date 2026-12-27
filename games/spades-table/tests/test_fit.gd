extends SceneTree
## Fit on the real scene at six window sizes (plus 320x640), Larger text off and on. On a screen
## without a sheet (bid, mid, nil, practice) every visible button and card and the status line lie
## inside the window, the page does not scroll, the header and action buttons are at least 44 px,
## and trick cards do not overlap the seat chips. The bid buttons lie inside the window and the
## table, do not overlap a seat chip or each other, show their whole text ("10" and "Nil" are never
## trimmed in English) and are at least 44 px. The spades badge does not overlap a trick card or a
## visible bid button. On a screen with a sheet (hand, review, review_deal, last) the sheet's buttons
## lie inside the window or inside a ScrollContainer that does. A first launch at each size must show
## all 13 hand cards inside the window, below the status line and above the action buttons, with the
## page no taller than the scroll area.
const Display = preload("res://scripts/kit/display.gd")
const SIZES := [Vector2i(320, 640), Vector2i(360, 592), Vector2i(375, 667), Vector2i(414, 896),
	Vector2i(430, 932), Vector2i(768, 1024), Vector2i(1024, 768)]
const PAGE_MODES := ["bid", "mid", "nil", "practice"]
const SHEET_MODES := ["hand", "review", "review_deal", "last"]
const MIN_PX := 44.0
const ROTATION_SLACK := 6.0
const PAGE_MARGIN := 18.0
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
	var watchdog := create_timer(240.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: fit watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://spades_v1.json", "user://spades_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


## A first launch at each size, without any resize afterwards.
func _check_launch() -> void:
	for size in SIZES:
		root.size = size
		var scene: Node = load("res://scenes/main.tscn").instantiate()
		root.add_child(scene)
		await _settle(10)
		var tag := "launch %dx%d" % [size.x, size.y]
		var tiny: bool = scene.layout.cards == scene.layout.TINY
		expect(scene.hud.title.is_visible_in_tree() or tiny, "%s: the game's name shows unless the cards are the smallest size" % tag)
		expect(scene.page.get_combined_minimum_size().y + PAGE_MARGIN <= scene.scroll.size.y + 0.5, "%s: the page with its margins does not scroll" % tag)
		var status: Rect2 = scene.hud.status.get_global_rect()
		var top_btn := INF
		for b in [scene.hud.undo_btn, scene.hud.hint_btn, scene.hud.last_btn]:
			if (b as Control).is_visible_in_tree():
				top_btn = minf(top_btn, (b as Control).get_global_rect().position.y)
		var n := 0
		for c in scene.hands[0]:
			if not scene.faces.has(c):
				continue
			var f: Control = scene.faces[c]
			if not f.is_visible_in_tree():
				continue
			n += 1
			var r := f.get_global_rect()
			expect(_inside(r, ROTATION_SLACK), "%s: hand card %s is inside the window" % [tag, f.accessibility_name])
			expect(r.position.y >= status.end.y - ROTATION_SLACK, "%s: hand card %s is below the status line" % [tag, f.accessibility_name])
			if top_btn != INF:
				expect(r.end.y <= top_btn + ROTATION_SLACK, "%s: hand card %s is above the action buttons" % [tag, f.accessibility_name])
		expect(n == 13, "%s: all 13 hand cards are visible (%d)" % [tag, n])
		_drop_bindings(scene)
		scene.queue_free()
		await _settle(2)


## The safe area binds viewport signals to controls the test frees; the game never frees its scene.
func _drop_bindings(scene: Node) -> void:
	for conn in root.size_changed.get_connections():
		var cb: Callable = conn["callable"]
		for arg in cb.get_bound_arguments():
			if arg is Node and (arg == scene or scene.is_ancestor_of(arg)):
				root.size_changed.disconnect(cb)
				break


func _run() -> void:
	_clean()
	Display.clear_saved()
	await _check_launch()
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
			for mode in PAGE_MODES + SHEET_MODES:
				scene.sheets.close_sheets()
				scene.qa_mode(mode)
				await _settle(3)
				Display.apply(scene)
				await _settle(3)
				var where := "%dx%d %s %s" % [size.x, size.y, "large" if large else "normal", mode]
				if mode in SHEET_MODES:
					_check_sheet(scene, where)
				else:
					_check_page(scene, where)
	Display.set_large_text(false)
	Display.clear_saved()
	_drop_bindings(scene)
	scene.queue_free()
	await _settle(2)
	_clean()
	print("test_fit: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _inside(r: Rect2, slack: float = 0.5) -> bool:
	var vis: Rect2 = root.get_visible_rect()
	return r.position.x >= -slack and r.position.y >= -slack and r.end.x <= vis.size.x + slack and r.end.y <= vis.size.y + slack


func _label(b: Node) -> String:
	var t = b.get("text")
	if t is String and t != "":
		return t
	return str(b.get("accessibility_name"))


func _seat_chips(scene: Node) -> Array:
	var out: Array = []
	for s in [1, 2, 3]:
		out.append(scene.hud.chips[s]["box"])
	return out


func _window_scale() -> float:
	return minf(float(root.size.x) / root.get_visible_rect().size.x, float(root.size.y) / root.get_visible_rect().size.y)


## A screen with no sheet: the table itself.
func _check_page(scene: Node, where: String) -> void:
	var hud = scene.hud
	expect(_inside(hud.status.get_global_rect()), "%s: the status line is inside the window" % where)
	expect(scene.page.get_combined_minimum_size().y <= scene.scroll.size.y + 0.5, "%s: the page does not scroll" % where)
	for c in scene.find_children("*", "BaseButton", true, false):
		var b := c as BaseButton
		if not b.is_visible_in_tree() or scene.sheet_layer.is_ancestor_of(b):
			continue
		expect(_inside(b.get_global_rect()), "%s: \"%s\" is inside the window" % [where, _label(b)])
	# Header and action buttons are at least 44 px in window pixels.
	var touch: Array = [hud.help_btn, hud.menu_btn, hud.undo_btn, hud.hint_btn, hud.last_btn, hud.key_btn]
	var scale := _window_scale()
	for b in touch:
		if not (b as Control).is_visible_in_tree():
			continue
		var s: Vector2 = (b as Control).size * scale
		expect(s.x + 0.5 >= MIN_PX and s.y + 0.5 >= MIN_PX, "%s: \"%s\" is at least 44 px (%dx%d)" % [where, _label(b), int(s.x), int(s.y)])
	# Trick cards do not overlap the seat chips.
	for c in scene.trick:
		if not scene.faces.has(c) or not (scene.faces[c] as Control).is_visible_in_tree():
			continue
		var tr: Rect2 = (scene.faces[c] as Control).get_global_rect()
		for chip in _seat_chips(scene):
			expect(not tr.grow(-0.5).intersects((chip as Control).get_global_rect().grow(-0.5)), "%s: a trick card does not overlap a seat chip" % where)
	# Hand cards are inside the window and do not sit on a trick card.
	for c in scene.hands[0]:
		if not scene.faces.has(c) or not (scene.faces[c] as Control).is_visible_in_tree():
			continue
		expect(_inside((scene.faces[c] as Control).get_global_rect(), ROTATION_SLACK), "%s: a hand card is inside the window" % where)
	_check_bids(scene, where)
	_check_badge(scene, where)


## The bid pad, when it shows: inside the window and the table, clear of the chips and of each
## other, the whole label visible, and a touch target of at least 44 px.
func _check_bids(scene: Node, where: String) -> void:
	var hud = scene.hud
	if not (hud.bid_pad as Control).is_visible_in_tree():
		return
	var table_r: Rect2 = (scene.table as Control).get_global_rect()
	var scale := _window_scale()
	var shown: Array = []
	for b in hud.bid_buttons:
		var btn := b as Button
		if not btn.is_visible_in_tree():
			continue
		shown.append(btn)
		var r := btn.get_global_rect()
		var tag := "%s: bid \"%s\"" % [where, btn.text]
		expect(_inside(r), "%s is inside the window" % tag)
		expect(table_r.grow(0.5).encloses(r), "%s is inside the table" % tag)
		expect(btn.size.x * scale + 0.5 >= MIN_PX and btn.size.y * scale + 0.5 >= MIN_PX, "%s is at least 44 px (%dx%d)" % [tag, int(btn.size.x), int(btn.size.y)])
		var font := btn.get_theme_font("font")
		var fs := btn.get_theme_font_size("font_size")
		var sb := btn.get_theme_stylebox("normal")
		var side := sb.get_content_margin(SIDE_LEFT) + sb.get_content_margin(SIDE_RIGHT)
		var text_w := font.get_string_size(btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		expect(text_w + side <= btn.size.x + 0.5, "%s shows its whole text (%d + %d > %d)" % [tag, int(text_w), int(side), int(btn.size.x)])
		for chip in _seat_chips(scene):
			expect(not r.grow(-0.5).intersects((chip as Control).get_global_rect().grow(-0.5)), "%s does not overlap a seat chip" % tag)
	for i in shown.size():
		for j in range(i + 1, shown.size()):
			var a: Rect2 = (shown[i] as Control).get_global_rect()
			var o: Rect2 = (shown[j] as Control).get_global_rect()
			expect(not a.grow(-0.5).intersects(o.grow(-0.5)), "%s: bid \"%s\" does not overlap \"%s\"" % [where, (shown[i] as Button).text, (shown[j] as Button).text])


## The spades badge, when it shows, sits clear of the trick cards and of a visible bid button.
func _check_badge(scene: Node, where: String) -> void:
	var badge: Control = scene.hud.spade_badge
	if not badge.is_visible_in_tree():
		return
	var r := badge.get_global_rect()
	for c in scene.trick:
		if not scene.faces.has(c) or not (scene.faces[c] as Control).is_visible_in_tree():
			continue
		expect(not r.grow(-0.5).intersects((scene.faces[c] as Control).get_global_rect().grow(-0.5)), "%s: the spades badge does not overlap a trick card" % where)
	for b in scene.hud.bid_buttons:
		if (b as Control).is_visible_in_tree():
			expect(not r.grow(-0.5).intersects((b as Control).get_global_rect().grow(-0.5)), "%s: the spades badge does not overlap a bid button" % where)


## A screen with a sheet: the sheet's buttons lie inside the window or inside a ScrollContainer that does.
func _check_sheet(scene: Node, where: String) -> void:
	expect(scene.sheets.is_open(), "%s: the sheet is open" % where)
	expect(_inside(scene.hud.status.get_global_rect()), "%s: the status line is inside the window" % where)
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
		var detail := ""
		if sc != null:
			detail = " (button %s, scroll %s, window %s)" % [str(r), str(sc.get_global_rect()), str(Rect2(Vector2.ZERO, root.size))]
		if not ok and sc != null:
			ok = _inside(sc.get_global_rect())
		expect(ok, "%s: sheet button \"%s\" is inside the window or its scroll area%s" % [where, _label(b), detail])
	expect(buttons >= 1, "%s: the sheet has buttons (%d)" % [where, buttons])
