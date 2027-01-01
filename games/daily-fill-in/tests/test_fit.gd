extends SceneTree
## The play screen fits the phone (scripts/fit.gd) at six sizes, Larger text off and on, in every state: only the list
## scrolls, everything lies on the screen, buttons are at least 44 pt and do not overlap, the page is square and its
## squares large enough to read, the sentence and every word are whole.

const Display = preload("res://scripts/kit/display.gd")
const Save = preload("res://scripts/save.gd")

const SIZES := [Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932), Vector2i(320, 568), Vector2i(1024, 1366), Vector2i(1366, 1024)]
const STATES := ["first", "small", "medium", "large", "number", "numberlarge", "hint1", "hint2", "numhint1", "clash", "solved", "endhint"]

var checks := 0
var failures := 0
var app = null


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)


func _initialize() -> void:
	create_timer(100.0).timeout.connect(func() -> void:
		print("FAIL: fit test watchdog")
		quit(1))
	run.call_deferred()


func run() -> void:
	var d := Save.defaults()
	d["lang"] = "en"
	Save.write(d)
	Display.clear_saved()
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await _frames(4)
	for state in STATES:
		app.qa_mode(state)
		for large in [false, true]:
			Display.set_large_text(large)
			for size in SIZES:
				root.size = size
				await _frames(2)
				app.rebuild()
				await _frames(5)
				_check(size, state, large)
	Display.set_large_text(false)
	app.queue_free()
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for _k in n:
		await process_frame


func _check(size: Vector2i, state: String, large: bool) -> void:
	var label := "%dx%d %s large=%s" % [size.x, size.y, state, str(large)]
	var vp: Vector2 = app.get_viewport_rect().size
	var screen := Rect2(Vector2.ZERO, vp).grow(0.5)
	var scale := minf(size.x / vp.x, size.y / vp.y)
	var page_h: float = app.margin.get_combined_minimum_size().y
	expect(page_h <= app.scroll.size.y + 0.5, "%s: the page fits (%.0f of %.0f)" % [label, page_h, app.scroll.size.y])
	for c in [app.view, app.sentence, app.title, app.place, app.tool_row]:
		expect(screen.encloses(c.get_global_rect()), "%s: %s is on the screen %s" % [label, c.name, str(c.get_global_rect())])
	var v = app.view
	var px: float = v.cell_px()
	var n: int = app.paper["n"]
	expect(Rect2(Vector2.ZERO, v.size).encloses(Rect2(v.origin() - Vector2(3, 3), Vector2(px * n + 6, px * n + 6))), "%s: the squares are inside the page" % label)
	if size.x >= 375 and size.y >= 667:
		expect(px >= 27.0, "%s: letters can be read (squares of %.0f)" % [label, px])
	expect(app.list_row.visible != app.end_row.visible, "%s: the list or the end" % label)
	var buttons: Array = [app.papers_btn, app.help_btn, app.menu_btn, app.back_btn, app.on_btn, app.undo_btn, app.rubber_btn, app.fits_btn, app.hint_btn, app.next_btn]
	buttons.append_array(app.list.tab_of.values())
	buttons = buttons.filter(func(b: Button) -> bool: return b.is_visible_in_tree())
	for b in buttons:
		var r: Rect2 = b.get_global_rect()
		expect(r.size.x * scale >= 43.9 and r.size.y * scale >= 43.9 or size.x < 375, "%s: %s is large enough (%.1f x %.1f)" % [label, b.accessibility_name, r.size.x * scale, r.size.y * scale])
		expect(screen.encloses(r), "%s: %s is on the screen (%s)" % [label, b.accessibility_name, str(r)])
		for other in buttons:
			expect(other == b or not other.get_global_rect().grow(-0.5).intersects(r.grow(-0.5)), "%s: %s stands alone" % [label, b.accessibility_name])
	var l: Label = app.sentence
	expect(l.get_visible_line_count() >= l.get_line_count() and l.get_theme_font_size("font_size") >= 16, "%s: the sentence is whole (%d of %d): %s" % [label, l.get_visible_line_count(), l.get_line_count(), l.text])
	if app.list_row.visible:
		expect(app.list.scroll.size.y >= 44.0, "%s: at least one line of words shows (%.0f)" % [label, app.list.scroll.size.y])
		for w in app.list.words:
			var b: Button = app.list.words[w]
			var wide := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
			expect(wide <= b.size.x and b.size.y * scale >= 43.9 or size.x < 375, "%s: %s fits its line (%.0f of %.0f, %.0f high)" % [label, b.text, wide, b.size.x, b.size.y])
			expect(b.get_global_rect().end.x <= vp.x + 0.5 and b.get_theme_font_size("font_size") >= 16, "%s: %s is on the screen" % [label, b.text])
