extends SceneTree
## The play screen fits the phone (scripts/fit.gd) at five sizes, Larger text off and on, in every state: nothing
## scrolls, everything lies on the screen, buttons are at least 44 pt on a phone 375 points wide, dice and mugs
## keep to their places and do not touch the board, the sentence is whole.

const Display = preload("res://scripts/kit/display.gd")
const Fit = preload("res://scripts/fit.gd")
const Save = preload("res://scripts/save.gd")
const I18n = preload("res://scripts/i18n.gd")

const SIZES := [Vector2i(375, 600), Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932), Vector2i(320, 568)]
const STATES := ["first", "mid", "full", "tale", "hint", "opened", "held", "exact", "late", "wait", "over"]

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
	var least := 44.0 if size.x >= 375 else 37.0  # the first iPhone SE and its like: 320 points
	var page_h: float = app.margin.get_combined_minimum_size().y
	expect(page_h <= vp.y + 0.5 and app.scroll.size.y + 0.5 >= page_h, "%s: the page fits (%.0f of %.0f)" % [label, page_h, vp.y])
	for c in [app.table_view, app.sentence, app.title]:
		expect(screen.encloses(c.get_global_rect()), "%s: %s is on the screen %s" % [label, c.name, str(c.get_global_rect())])
	var t = app.table_view
	expect(t.size.y >= 225.0, "%s: the table has room (%.0f)" % [label, t.size.y])
	var inside := Rect2(Vector2.ZERO, t.size).grow(0.5)
	expect(inside.encloses(t.board()) and t.board().size.y >= 70.0, "%s: the board has room (%s)" % [label, str(t.board())])
	for i in app.who.size():
		var n: int = app.game.rolled[i + 1]
		expect(inside.encloses(t.mug_rect(i)) and not t.mug_rect(i).intersects(t.board()), "%s: mug %d stands free" % [label, i])
		for k in n:
			var r: Rect2 = t.other_spot(i, k, n)
			expect(r.size.x >= 21.0 and inside.encloses(r) and not r.intersects(t.board()), "%s: die %d of %d under mug %d is at least 21 px and free (%s)" % [label, k, n, i, str(r)])
			for j in k:
				expect(not r.intersects(t.other_spot(i, j, n)), "%s: dice under mug %d lie apart" % [label, i])
	for k in app.game.rolled[0]:
		var r2: Rect2 = t.my_spot(k, app.game.rolled[0])
		expect(r2.size.x >= 44.0 and inside.encloses(r2) and not r2.intersects(t.board()), "%s: your die %d is large and free" % [label, k])
	var buttons: Array = ([app.log_btn, app.help_btn, app.menu_btn, app.hint_btn, app.less_btn, app.more_btn, app.doubt_btn, app.spot_btn, app.go_btn] + app.face_btns).filter(func(b: Button) -> bool: return b.visible)
	expect(app.title.get_theme_font("font").get_string_size(app.title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, app.title.get_theme_font_size("font_size")).x <= app.title.size.x + 0.5, "%s: the title fits" % label)
	for b in buttons:
		var r: Rect2 = b.get_global_rect()
		expect(r.size.x * scale >= 44.0 - 0.1 and r.size.y * scale >= 44.0 - 0.1, "%s: %s is at least 44 pt (%.1f x %.1f)" % [label, b.accessibility_name, r.size.x * scale, r.size.y * scale])
		expect(screen.encloses(r), "%s: %s is on the screen (%s)" % [label, b.accessibility_name, str(r)])
		for other in buttons:
			expect(other == b or not other.get_global_rect().intersects(r), "%s: %s stands alone" % [label, b.accessibility_name])
	var l: Label = app.sentence
	expect(l.get_visible_line_count() >= l.get_line_count(), "%s: the sentence is whole (%d of %d): %s" % [label, l.get_visible_line_count(), l.get_line_count(), l.text])
	expect(l.get_theme_font_size("font_size") >= 16, "%s: the sentence is 16 px or more" % label)
	for g in [app.doubt_btn, app.spot_btn, app.go_btn]:
		if g.visible:
			expect(g.get_theme_font_size("font_size") >= 16 and g.get_theme_font("font").get_multiline_string_size(g.text, HORIZONTAL_ALIGNMENT_LEFT, g.size.x - 16.0, g.get_theme_font_size("font_size")).y <= g.size.y, "%s: %s holds its words" % [label, g.text])
