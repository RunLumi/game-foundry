extends SceneTree
## The play screen fits the phone (scripts/fit.gd) at five sizes, Larger text off and on, in every state: nothing
## scrolls, everything lies on the screen, buttons and cards are at least 44 pt on a phone 375 points wide,
## the top storey is whole with its sign beside its cards, the three doors are readable, the sentence holds its words.

const Display = preload("res://scripts/kit/display.gd")
const Save = preload("res://scripts/save.gd")

const SIZES := [Vector2i(375, 600), Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932), Vector2i(320, 568)]
const STATES := ["first", "mid", "pair", "five", "triple", "stuck", "lead", "bell", "hint", "ways", "refused", "picked", "won", "lost"]

var checks := 0
var failures := 0
var app = null


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 40:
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
	var least := 44.0 if size.x >= 375 else 36.0  # a phone 320 points wide: thirteen cards share it
	var page_h: float = app.margin.get_combined_minimum_size().y
	expect(page_h <= vp.y + 0.5 and app.scroll.size.y + 0.5 >= page_h, "%s: the page fits (%.0f of %.0f)" % [label, page_h, vp.y])
	for c in [app.house, app.doors, app.hand_view, app.sentence, app.title]:
		expect(screen.encloses(c.get_global_rect()), "%s: %s is on the screen %s" % [label, c.name, str(c.get_global_rect())])
	var h = app.house
	var inside := Rect2(Vector2.ZERO, h.size).grow(0.5)
	var last: int = h.storeys.size() - 1
	expect(h.size.y >= 120.0, "%s: the house has room (%.0f)" % [label, h.size.y])
	if last >= 0:
		expect(inside.encloses(h.storey_rect(last)), "%s: the top storey is whole %s in %s" % [label, str(h.storey_rect(last)), str(h.size)])
		for k in h.storeys[last]["cards"].size():
			var c: Rect2 = h.card_rect(last, k)
			expect(inside.encloses(c) and not c.grow(4.0).intersects(h.sign_rect(last)), "%s: card %d of the top storey stands beside the sign" % [label, k])
			expect(c.size.x * scale >= 33.0 and (k == 0 or c.position.x - h.card_rect(last, k - 1).position.x >= 26.0), "%s: and can be read (%.0f wide)" % [label, c.size.x])
	for i in 3:
		expect(Rect2(Vector2.ZERO, app.doors.size).grow(0.5).encloses(app.doors.door_rect(i)) and app.doors.text_room(i) >= 50.0, "%s: door %d" % [label, i])
	expect(app.doors.px >= 16 and h.px >= 16, "%s: names are 16 px or more" % label)
	var buttons: Array = [app.score_btn, app.help_btn, app.menu_btn, app.hint_btn, app.ways_btn, app.back_btn, app.go_btn]
	for b in buttons:
		var r: Rect2 = b.get_global_rect()
		expect(r.size.x * scale >= 44.0 - 0.1 and r.size.y * scale >= 44.0 - 0.1, "%s: %s is at least 44 pt (%.1f x %.1f)" % [label, b.accessibility_name, r.size.x * scale, r.size.y * scale])
		expect(screen.encloses(r), "%s: %s is on the screen (%s)" % [label, b.accessibility_name, str(r)])
		for other in buttons:
			expect(other == b or not other.get_global_rect().intersects(r), "%s: %s stands alone" % [label, b.accessibility_name])
	for i in app.hand_view.buttons.size():
		var b = app.hand_view.buttons[i]
		var r2: Rect2 = b.get_global_rect()
		expect(r2.size.x * scale >= least - 0.1 and r2.size.y * scale >= least - 0.1, "%s: card %d can be touched (%.1f x %.1f)" % [label, i, r2.size.x * scale, r2.size.y * scale])
		expect(screen.encloses(r2), "%s: card %d is on the screen" % [label, i])
		for j in i:
			expect(not app.hand_view.buttons[j].get_global_rect().grow(-0.5).intersects(r2), "%s: cards %d and %d do not share a place to touch" % [label, j, i])
	expect(app.hand_view.buttons.size() == app.game.hand(0).size(), "%s: every card is there" % label)
	var l: Label = app.sentence
	expect(l.get_visible_line_count() >= l.get_line_count(), "%s: the sentence is whole (%d of %d): %s" % [label, l.get_visible_line_count(), l.get_line_count(), l.text])
	expect(l.get_theme_font_size("font_size") >= 16, "%s: the sentence is 16 px or more" % label)
	expect(app.title.get_theme_font("font").get_string_size(app.title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, app.title.get_theme_font_size("font_size")).x <= app.title.size.x + 0.5, "%s: the title fits" % label)
	var g: Button = app.go_btn
	expect(g.get_theme_font_size("font_size") >= 16 and g.get_theme_font("font").get_multiline_string_size(g.text, HORIZONTAL_ALIGNMENT_LEFT, g.size.x - 16.0, g.get_theme_font_size("font_size")).y <= g.size.y, "%s: %s holds its words" % [label, g.text])
