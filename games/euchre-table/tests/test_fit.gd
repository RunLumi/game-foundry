extends SceneTree
## Fit on the real scene at six window sizes, Larger text off and on, for the screens that carry the
## most: on a screen without a sheet, every visible button and card and the status line lie inside
## the window, the page does not scroll, the header, action and call buttons are at least 44 px,
## the call buttons do not overlap the turned card, the seat chips or each other, and trick cards do
## not overlap the seat chips. On a screen with a sheet (hand, review, last), the sheet's buttons lie
## inside the window or inside a ScrollContainer that does.
const Display = preload("res://scripts/kit/display.gd")
const SIZES := [Vector2i(360, 592), Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932),
	Vector2i(768, 1024), Vector2i(1024, 768)]
const MODES := ["call", "call2", "mid", "discard", "alone", "hand", "review", "last", "practice"]
const SHEET_MODES := ["hand", "review", "last"]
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
	var watchdog := create_timer(240.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: fit watchdog")
		quit(1))
	call_deferred("_run")


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


## A first launch at each size, without any resize afterwards: the game's name shows and the cards
## have the size meant for the window. (1.1.0 first measured itself before it had a width.)
func _check_launch() -> void:
	for size in SIZES:
		root.size = size
		var scene: Node = load("res://scenes/main.tscn").instantiate()
		root.add_child(scene)
		await _settle(8)
		var tag := "launch %dx%d" % [size.x, size.y]
		expect(scene.hud.title.is_visible_in_tree(), "%s: the game's name shows" % tag)
		var tall: bool = scene.scroll.size.y >= scene.layout.SMALL_BELOW_H
		expect(scene.layout.cards == (scene.layout.FULL if tall else scene.layout.SMALL), "%s: card size for the window (%s)" % [tag, scene.layout.cards["hand"]])
		expect(scene.page.get_combined_minimum_size().y <= scene.scroll.size.y + 0.5, "%s: the page does not scroll" % tag)
		scene.queue_free()
		await _settle(2)


func _run() -> void:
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
			for mode in MODES:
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
	scene.queue_free()
	await _settle(2)
	print("test_fit: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _inside(r: Rect2) -> bool:
	var vis: Rect2 = root.get_visible_rect()
	return r.position.x >= -0.5 and r.position.y >= -0.5 and r.end.x <= vis.size.x + 0.5 and r.end.y <= vis.size.y + 0.5


func _scale() -> float:
	var vis: Rect2 = root.get_visible_rect()
	var win := Vector2(root.size)
	return minf(win.x / vis.size.x, win.y / vis.size.y)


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


## A screen with no sheet: the table itself.
func _check_page(scene: Node, where: String) -> void:
	var hud = scene.hud
	var scale := _scale()
	expect(_inside(hud.status.get_global_rect()), "%s: the status line is inside the window" % where)
	expect(scene.page.get_combined_minimum_size().y <= scene.scroll.size.y + 0.5, "%s: the page does not scroll" % where)
	for c in scene.find_children("*", "BaseButton", true, false):
		var b := c as BaseButton
		if not b.is_visible_in_tree() or scene.sheet_layer.is_ancestor_of(b):
			continue
		expect(_inside(b.get_global_rect()), "%s: \"%s\" is inside the window" % [where, _label(b)])
	# Header, action and call buttons are at least 44 px in window pixels.
	var touch: Array = [hud.help_btn, hud.menu_btn, hud.undo_btn, hud.hint_btn, hud.last_btn, hud.key_btn]
	for line in hud.call_lines:
		for b in line.get_children():
			if (b as Control).is_visible_in_tree():
				touch.append(b)
	for b in touch:
		if not (b as Control).is_visible_in_tree():
			continue
		var s: Vector2 = (b as Control).size * scale
		expect(s.x + 0.5 >= MIN_PX and s.y + 0.5 >= MIN_PX, "%s: \"%s\" is at least 44 px (%dx%d)" % [where, _label(b), int(s.x), int(s.y)])
	# Calling: the call buttons do not overlap the turned card, the seat chips or each other.
	if hud.call_row.is_visible_in_tree():
		var rects: Array = []
		for line in hud.call_lines:
			for b in line.get_children():
				if (b as Control).is_visible_in_tree():
					rects.append([_label(b), (b as Control).get_global_rect()])
		for i in rects.size():
			var r: Rect2 = rects[i][1]
			for chip in _seat_chips(scene):
				expect(not r.grow(-0.5).intersects((chip as Control).get_global_rect().grow(-0.5)), "%s: \"%s\" does not overlap a seat chip" % [where, rects[i][0]])
			if scene.up >= 0 and scene.faces.has(scene.up) and (scene.faces[scene.up] as Control).is_visible_in_tree():
				expect(not r.grow(-0.5).intersects((scene.faces[scene.up] as Control).get_global_rect().grow(-0.5)), "%s: \"%s\" does not overlap the turned card" % [where, rects[i][0]])
			for j in range(i + 1, rects.size()):
				expect(not r.grow(-0.5).intersects(rects[j][1].grow(-0.5)), "%s: \"%s\" does not overlap \"%s\"" % [where, rects[i][0], rects[j][0]])
	# Trick cards do not overlap the seat chips.
	for c in scene.trick:
		if not scene.faces.has(c) or not (scene.faces[c] as Control).is_visible_in_tree():
			continue
		var tr: Rect2 = (scene.faces[c] as Control).get_global_rect()
		for chip in _seat_chips(scene):
			expect(not tr.grow(-0.5).intersects((chip as Control).get_global_rect().grow(-0.5)), "%s: a trick card does not overlap a seat chip" % where)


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
