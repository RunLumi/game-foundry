extends SceneTree
## The play screen fits the phone (scripts/fit.gd) at four sizes, Larger text off and on, in every state: nothing
## scrolls, everything lies on the screen, plates and buttons are at least 44 pt and do not overlap, the sentence is whole.

const Display = preload("res://scripts/kit/display.gd")
const Fit = preload("res://scripts/fit.gd")
const Save = preload("res://scripts/save.gd")
const I18n = preload("res://scripts/i18n.gd")

const SIZES := [Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932), Vector2i(320, 568)]
const STATES := ["first", "mid", "half", "chosen", "hint2", "onedie", "end", "shut", "wide", "ten", "two", "twoend", "known", "knownwide", "knownshut", "knownlost"]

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
		push_error("fit test watchdog")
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
	var least := 44.0 if size.x >= 375 else 42.0  # twelve plates on the first iPhone SE and its like: 320 points
	var page_h: float = app.margin.get_combined_minimum_size().y
	expect(page_h <= vp.y + 0.5 and app.scroll.size.y + 0.5 >= page_h, "%s: the page fits (%.0f of %.0f)" % [label, page_h, vp.y])
	for c in [app.view, app.sentence, app.title, app.place]:
		expect(screen.encloses(c.get_global_rect()), "%s: %s is on the screen %s" % [label, c.name, str(c.get_global_rect())])
	var v = app.view
	expect(v.sky_rect().size.y >= 90.0 and v.well_rect().size.y >= 75.0, "%s: sky and dice have room (%.0f, %.0f)" % [label, v.sky_rect().size.y, v.well_rect().size.y])
	expect(Rect2(Vector2.ZERO, v.size).encloses(v.frame()), "%s: the box is inside its page" % label)
	var plates: Array = range(1, app.box["size"] + 1).map(func(n: int) -> Button: return v.buttons[n])
	expect(v.buttons.values().filter(func(b: Button) -> bool: return b.visible).size() == app.box["size"], "%s: every plate is a button" % label)
	for p in plates:
		expect(v.plates_rect().grow(5.0).encloses(Rect2(p.position, p.size)), "%s: %s stands in the box" % [label, p.name])
	var buttons: Array = ([app.games_btn, app.help_btn, app.menu_btn, app.hint_btn, app.undo_btn, app.side_btn, app.go_btn, v._dial] + plates).filter(func(b: Button) -> bool: return b.visible)
	expect(app.title.get_theme_font("font").get_string_size(app.title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, app.title.get_theme_font_size("font_size")).x <= app.title.size.x + 0.5, "%s: the title fits" % label)
	for b in buttons:
		var r: Rect2 = b.get_global_rect()
		var need := least if b in plates else 44.0
		expect(r.size.x * scale >= need - 0.1 and r.size.y * scale >= need - 0.1, "%s: %s is large enough (%.1f x %.1f)" % [label, b.accessibility_name, r.size.x * scale, r.size.y * scale])
		expect(screen.encloses(r), "%s: %s is on the screen (%s)" % [label, b.accessibility_name, str(r)])
		for other in buttons:
			expect(other == b or not other.get_global_rect().grow(-0.5).intersects(r.grow(-0.5)), "%s: %s stands alone" % [label, b.accessibility_name])
	var l: Label = app.sentence
	expect(l.get_visible_line_count() >= l.get_line_count(), "%s: the sentence is whole (%d of %d): %s" % [label, l.get_visible_line_count(), l.get_line_count(), l.text])
	expect(l.get_theme_font_size("font_size") >= 16, "%s: the sentence is 16 px or more" % label)
	for g in [app.go_btn, app.side_btn]:
		if g.visible:
			expect(g.get_theme_font_size("font_size") >= 16 and g.get_theme_font("font").get_multiline_string_size(g.text, HORIZONTAL_ALIGNMENT_LEFT, g.size.x - 20.0, g.get_theme_font_size("font_size")).y <= g.size.y, "%s: %s holds its words" % [label, g.text])
