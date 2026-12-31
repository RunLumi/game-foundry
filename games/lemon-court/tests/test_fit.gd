extends SceneTree
## The play screen fits the phone (scripts/fit.gd) at five sizes, Larger text off and on, in every state: nothing
## but the table scrolls, everything lies on the screen, buttons and the tiles of the hand are at least 44 pt on
## a phone 375 points wide, tiles on the table at least 34 px wide unless a run is longer than the screen, the
## sentence is whole.

const Display = preload("res://scripts/kit/display.gd")
const Fit = preload("res://scripts/fit.gd")
const Save = preload("res://scripts/save.gd")
const I18n = preload("res://scripts/i18n.gd")

const SIZES := [Vector2i(375, 600), Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932), Vector2i(320, 568)]
const STATES := ["first", "mid", "chosen", "hint", "laid", "bad", "look", "crowded", "many", "over"]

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
	for c in [app.table_view, app.rack, app.sentence]:
		expect(screen.encloses(c.get_global_rect()), "%s: %s is on the screen %s" % [label, c.name, str(c.get_global_rect())])
	expect(app.table_view.size.y >= 145.0, "%s: the table has room (%.0f)" % [label, app.table_view.size.y])
	expect(app.rack.tile_size().x * scale >= least - 0.1, "%s: tiles of the hand are %.0f pt" % [label, app.rack.tile_size().x * scale])
	for id in app.mine:
		var at: Rect2 = app.rack.spot(id)
		expect(at.position.y >= app.rack.global_position.y and at.end.y <= app.rack.get_global_rect().end.y, "%s: tile %d stands in the rack" % [label, id])
	for i in app.work.size():
		var f: Rect2 = app.table_view.frame(i)
		expect(f.position.x >= 0.0 and f.end.x <= vp.x, "%s: group %d is between the edges" % [label, i])
		expect(f.size.x / app.work[i].size() >= minf(34.0, (vp.x - 22.0) / app.work[i].size()), "%s: group %d has tiles %.0f wide" % [label, i, f.size.x / app.work[i].size()])
		for j in range(i):
			expect(not f.grow(-0.5).intersects(app.table_view.frame(j).grow(-0.5)), "%s: groups %d and %d lie apart" % [label, i, j])
	var buttons: Array = [app.help_btn, app.menu_btn, app.sort_btn, app.undo_btn, app.hint_btn, app.go_btn] + app.chips
	for b in buttons:
		var r: Rect2 = b.get_global_rect()
		expect(r.size.x * scale >= 44.0 - 0.1 and r.size.y * scale >= 44.0 - 0.1, "%s: %s is at least 44 pt (%.1f x %.1f)" % [label, b.accessibility_name, r.size.x * scale, r.size.y * scale])
		expect(screen.encloses(r), "%s: %s is on the screen (%s)" % [label, b.accessibility_name, str(r)])
		for other in buttons:
			expect(other == b or not other.get_global_rect().intersects(r), "%s: %s stands alone" % [label, b.accessibility_name])
	var l: Label = app.sentence
	expect(l.get_visible_line_count() >= l.get_line_count(), "%s: the sentence is whole (%d of %d): %s" % [label, l.get_visible_line_count(), l.get_line_count(), l.text])
	expect(l.get_theme_font_size("font_size") >= 16, "%s: the sentence is 16 px or more" % label)
	var g: Button = app.go_btn
	expect(g.get_theme_font("font").get_multiline_string_size(g.text, HORIZONTAL_ALIGNMENT_LEFT, g.size.x - 20.0, g.get_theme_font_size("font_size")).y <= g.size.y, "%s: the main button holds its words" % label)
