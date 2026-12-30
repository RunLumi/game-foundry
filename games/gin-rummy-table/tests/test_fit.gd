extends SceneTree
## Fit on the real scene at seven window sizes, Larger text off and on: the page does not scroll;
## header, status, buttons and cards are inside the window; buttons are at least 44 px and hand
## cards 40 px wide; your cards, the piles and the computer's cards keep apart; the table does not
## move when the status changes. Sheets keep their buttons inside the window or a scroll area.
const Display = preload("res://scripts/kit/display.gd")
const CardFace = preload("res://scripts/card.gd")
const R = preload("res://scripts/rules.gd")
const SIZES := [Vector2i(320, 640), Vector2i(360, 592), Vector2i(375, 667), Vector2i(414, 896),
	Vector2i(430, 932), Vector2i(768, 1024), Vector2i(1024, 768)]
const TABLE := ["launch", "mid", "ready", "swap"]
const SHEETS := ["knock", "gin", "win", "swapped", "menu", "help", "language"]
const MIN_PX := 44.0
const HAND_PX := 40.0
const LIFT := 12.0
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(200.0).timeout.connect(func() -> void:
		push_error("FAIL: fit watchdog")
		quit(1))
	call_deferred("_run")


func _settle(n: int = 4) -> void:
	for i in n:
		await process_frame


func _scale() -> float:
	return minf(float(root.size.x) / root.get_visible_rect().size.x, float(root.size.y) / root.get_visible_rect().size.y)


func _inside(r: Rect2) -> bool:
	return root.get_visible_rect().grow(0.6).encloses(r)


func _rect(scene: Node, c: int) -> Rect2:
	var f: Control = scene.faces[c]
	var r := Rect2(f.global_position, f.size)
	if f.lifted:
		r.position.y -= LIFT
		r.size.y += LIFT
	return r


func _table(scene: Node, where: String) -> void:
	var need: float = scene.margin.get_combined_minimum_size().y
	expect(need <= scene.scroll.size.y + 0.5, "%s: the page does not scroll (%d > %d)" % [where, int(need), int(scene.scroll.size.y)])
	expect(_inside(scene.status.get_global_rect()), "%s: the status line is inside the window" % where)
	for b in [scene.help_btn, scene.menu_btn, scene.undo_btn, scene.hint_btn, scene.key_btn, scene.knock_btn]:
		if not (b as Control).is_visible_in_tree():
			continue
		var r: Rect2 = b.get_global_rect()
		expect(_inside(r), "%s: \"%s\" is inside the window (%s)" % [where, b.accessibility_name, r])
		expect(r.size.x * _scale() + 0.5 >= MIN_PX and r.size.y * _scale() + 0.5 >= MIN_PX, "%s: \"%s\" is at least 44 px" % [where, b.accessibility_name])
	var mine: Array = scene.st["hands"][0]
	var top := INF
	for c in mine:
		var r := _rect(scene, c)
		top = minf(top, r.position.y)
		expect(_inside(r), "%s: %s is inside the window" % [where, R.short_of(c)])
		expect(r.size.x * _scale() >= HAND_PX, "%s: hand cards are at least 40 px wide (%.1f)" % [where, r.size.x * _scale()])
		for d in mine:
			if d > c:
				expect(not r.grow(-0.5).intersects(_rect(scene, d).grow(-0.5)), "%s: %s and %s do not overlap" % [where, R.short_of(c), R.short_of(d)])
		expect(r.end.y <= scene.status.get_global_rect().position.y + 0.5, "%s: the hand lies above the status line" % where)
	var pile: Rect2 = scene.board.discard_slot.get_global_rect()
	expect(pile.end.y <= top + 0.5, "%s: the piles lie above your hand" % where)
	expect((scene.board.you_score as Control).get_global_rect().end.y - 10.0 <= top + LIFT, "%s: your score is clear of your hand" % where)  # the line box ends below the digits
	for b in scene.board.backs:
		if b.visible:
			expect(_inside(b.get_global_rect()) and b.get_global_rect().end.y <= pile.position.y + 0.5, "%s: the computer's cards are above the piles" % where)


func _sheet(scene: Node, where: String) -> void:
	expect(scene.sheets.is_open(), "%s: a sheet is open" % where)
	for b in scene.sheet_layer.find_children("*", "BaseButton", true, false):
		if not (b as Control).is_visible_in_tree() or b is CardFace:
			continue
		var r: Rect2 = b.get_global_rect()
		expect(r.position.x >= -0.6 and r.end.x <= root.get_visible_rect().size.x + 0.6, "%s: \"%s\" is not cut at the side" % [where, b.accessibility_name])
		expect(r.size.y * _scale() + 0.5 >= MIN_PX, "%s: \"%s\" is at least 44 px high" % [where, b.accessibility_name])
	for sc in scene.sheet_layer.find_children("*", "ScrollContainer", true, false):
		expect(_inside(sc.get_global_rect()), "%s: the sheet is inside the window (%s)" % [where, sc.get_global_rect()])
		var inner: Control = sc.get_child(0)
		expect(inner.size.x <= sc.size.x + 0.5, "%s: nothing widens the sheet (%d > %d)" % [where, int(inner.size.x), int(sc.size.x)])


func _run() -> void:
	Display.clear_saved()
	root.size = SIZES[0]
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(6)
	for large in [false, true]:
		Display.set_large_text(large)
		for size in SIZES:
			root.size = size
			await _settle()
			for mode in TABLE + SHEETS:
				scene.sheets.close_sheets()
				scene.qa_mode(mode)
				scene.instant = true
				Display.apply(scene)
				await _settle()
				var where := "%dx%d%s %s" % [size.x, size.y, " large" if large else "", mode]
				if mode in SHEETS:
					_sheet(scene, where)
				else:
					_table(scene, where)
			scene.sheets.close_sheets()
			scene.qa_mode("mid")
			await _settle()
			var at: float = scene.board.root.size.y
			scene.note = "Computer took this card: queen of diamonds."
			scene.render()
			await _settle()
			expect(is_equal_approx(scene.board.root.size.y, at), "%dx%d%s: the table keeps still when the status changes (%.1f, %.1f)" % [size.x, size.y, " large" if large else "", at, scene.board.root.size.y])
			scene.note = ""
	Display.set_large_text(false)
	Display.clear_saved()
	print("test_fit: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
