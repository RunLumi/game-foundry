extends SceneTree
## The play screen fits the phone at four sizes, Larger text off and on, on the first house, on two of the largest
## (six by seven: houses 179 and 176, counted from 0) and on the one with the most windows, awake and asleep: no visible control passes the edge of the screen,
## nothing scrolls, every window is a target of at least 44 pt on a phone 375 points wide or wider and of at least
## 40 pt at 320, windows overlap neither each other nor the header nor the pavement, the other buttons are at least
## 44 pt, and the sentence is whole. Sizes are in points of the phone: the canvas is 375 wide and is scaled to it.
## Prints the smallest window found at each size, then checks=N failures=M.

const Display = preload("res://scripts/kit/display.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Houses = preload("res://scripts/houses.gd")
const Save = preload("res://scripts/save.gd")
const I18n = preload("res://scripts/i18n.gd")

const SIZES := [Vector2i(320, 568), Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932)]
## [house, presses of a shortest way already made]: the first house and the largest fronts, awake and asleep.
const STATES := [[0, 0], [0, 99], [179, 0], [179, 99], [176, 0], [176, 3]]
const WINDOW_PT := 44.0
const WINDOW_PT_320 := 40.0
const BUTTON_PT := 44.0

var checks := 0
var failures := 0
var app = null
var least_window := {}  # size -> [points, house, larger text]
var least_button := {}  # size -> [points, name]


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)


func _initialize() -> void:
	create_timer(200.0).timeout.connect(func() -> void:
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
	expect(int(Houses.all()[179]["front"]["w"]) == 6 and int(Houses.all()[179]["front"]["h"]) == 7 and int(Houses.all()[176]["front"]["h"]) == 7, "houses 179 and 176 are six by seven")
	var most := 0
	for i in Houses.count():
		if int(Houses.all()[i]["front"]["n"]) > int(Houses.all()[most]["front"]["n"]):
			most = i
	expect(int(Houses.all()[most]["front"]["n"]) == 42 and int(Houses.all()[most]["front"]["h"]) == 7, "house %d has the most windows of all (%d)" % [most, Houses.all()[most]["front"]["n"]])
	var states: Array = STATES + [[most, 0], [most, 99]]
	for large in [false, true]:
		Display.set_large_text(large)
		for size in SIZES:
			root.size = size
			await _frames(2)
			for state in states:
				QaStage.stage(app, state[0], state[1])
				await _frames(4)
				_check(size, state[0], large)
			# The longest things the pavement says: the hint's sentences.
			app.qa_mode("astray")
			await _frames(3)
			_check(size, app.index, large, "astray")
			QaStage.stage(app, 179, 0)
			app.on_hint()
			await _frames(3)
			_check(size, 179, large, "hint")
	Display.set_large_text(false)
	app.queue_free()
	Save.write(Save.defaults())
	Display.clear_saved()
	for size in SIZES:
		var w: Array = least_window.get(size, [0.0, -1, false])
		var b: Array = least_button.get(size, [0.0, ""])
		print("%dx%d: smallest window %.1f pt (house %d%s), smallest other button %.1f pt (%s)" % [size.x, size.y, w[0], w[1], ", larger text" if w[2] else "", b[0], b[1]])
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for _k in n:
		await process_frame


func _check(size: Vector2i, house: int, large: bool, what: String = "") -> void:
	var label := "%dx%d house %d%s%s%s" % [size.x, size.y, house, " asleep" if app.solved else "", " " + what if what != "" else "", " larger text" if large else ""]
	var vp: Vector2 = app.get_viewport_rect().size
	var screen := Rect2(Vector2.ZERO, vp).grow(0.5)
	var scale := minf(size.x / vp.x, size.y / vp.y)
	expect(absf(vp.x * scale - size.x) < 1.0 and absf(vp.y * scale - size.y) < 1.0, "%s: the canvas fills the phone (%s at %.3f)" % [label, str(vp), scale])
	# The moon, when it is out, stands whole in the sky: inside the picture, above the roof under it, at least 16 across.
	if app.solved:
		var hv = app.house_view
		var m: Rect2 = hv.moon_rect()
		var w := int(hv.front["w"])
		var roof: float = hv.origin.y + float(hv.facade.tops[w - 1]) * hv.cell - hv.cell * 0.54
		expect(m.position.y >= 0.0 and m.end.x <= hv.size.x and m.position.x >= 0.0, "%s: the moon is inside the picture (%s)" % [label, str(m)])
		expect(m.end.y <= roof + 0.5, "%s: the moon is above the roof (%.1f against %.1f)" % [label, m.end.y, roof])
		expect(m.size.x >= 16.0, "%s: the moon is at least 16 across (%.1f)" % [label, m.size.x])
	# Nothing visible passes the edge of the screen.
	var out: Array[String] = []
	var seen := 0
	for node in app.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree():
			continue
		seen += 1
		if not screen.encloses(c.get_global_rect()):
			out.append("%s %s %s" % [c.get_class(), c.name, str(c.get_global_rect())])
	expect(out.is_empty() and seen > 15, "%s: no visible control passes the edge of the screen (%d looked at): %s" % [label, seen, ", ".join(out.slice(0, 4))])
	expect(app.frame.find_children("*", "ScrollContainer", true, false).is_empty(), "%s: nothing scrolls" % label)
	expect(app.frame.get_combined_minimum_size().y <= vp.y + 0.5 and app.frame.get_combined_minimum_size().x <= vp.x + 0.5, "%s: the screen asks for no more room than there is (%s of %s)" % [label, str(app.frame.get_combined_minimum_size()), str(vp)])
	expect(not app.pages.is_open(), "%s: no page is open" % label)
	# The house and its windows.
	var v = app.house_view
	var header: Rect2 = (app.sign_btn.get_parent().get_parent() as Control).get_global_rect()
	var pavement: Rect2 = (app.sentence.get_parent().get_parent() as Control).get_global_rect()
	var view: Rect2 = v.get_global_rect()
	expect(header.end.y <= view.position.y + 0.5 and view.end.y <= pavement.position.y + 0.5 and view.size.y > 100.0, "%s: header, house and pavement stand one under the other" % label)
	expect(absf(pavement.end.y - vp.y) < 1.0, "%s: the pavement reaches the lower edge" % label)
	expect(v.buttons.size() == int(app.house["front"]["n"]), "%s: every window is a button" % label)
	var need := WINDOW_PT if size.x >= 375 else WINDOW_PT_320
	var smallest := 1e9
	for b in v.buttons:
		var r: Rect2 = b.get_global_rect()
		smallest = minf(smallest, minf(r.size.x, r.size.y) * scale)
		expect(view.grow(0.5).encloses(r), "%s: %s is inside the house's part of the screen (%s in %s)" % [label, b.accessibility_name, str(r), str(view)])
		expect(not r.grow(-0.5).intersects(header) and not r.grow(-0.5).intersects(pavement), "%s: %s touches neither the header nor the pavement" % [label, b.accessibility_name])
		for chrome in [app.sign_btn, app.help_btn, app.menu_btn, app.sentence, app.undo_btn, app.hint_btn, app.again_btn, app.next_btn]:
			expect(not chrome.is_visible_in_tree() or not r.grow(-0.5).intersects(chrome.get_global_rect()), "%s: %s is clear of %s" % [label, b.accessibility_name, chrome.name])
	expect(smallest >= need - 0.1, "%s: every window is at least %.0f pt (the smallest is %.1f)" % [label, need, smallest])
	if not least_window.has(size) or smallest < least_window[size][0]:
		least_window[size] = [smallest, house, large]
	for i in v.buttons.size():
		for j in range(i + 1, v.buttons.size()):
			expect(not v.buttons[i].get_global_rect().grow(-0.5).intersects(v.buttons[j].get_global_rect().grow(-0.5)), "%s: windows %d and %d do not overlap" % [label, i, j])
	# The whole drawing: the roof over the highest window stays under the header.
	var top_of_roof: float = view.position.y + v.origin.y - v.cell * 0.12 - v.cell * 0.42
	expect(top_of_roof >= header.end.y - 0.5, "%s: the roof stays under the header (%.0f, header to %.0f)" % [label, top_of_roof, header.end.y])
	# The other buttons.
	var buttons: Array = [app.sign_btn, app.help_btn, app.menu_btn, app.undo_btn, app.hint_btn, app.again_btn, app.next_btn].filter(func(b: Button) -> bool: return b.visible)
	expect(buttons.size() == (5 if app.solved else 6), "%s: the buttons of this state are shown (%d)" % [label, buttons.size()])
	for b in buttons:
		var r: Rect2 = b.get_global_rect()
		var pt := minf(r.size.x, r.size.y) * scale
		if not least_button.has(size) or pt < least_button[size][0]:
			least_button[size] = [pt, b.accessibility_name]
		expect(pt >= BUTTON_PT - 0.1, "%s: %s is at least 44 pt (%.1f x %.1f)" % [label, b.accessibility_name, r.size.x * scale, r.size.y * scale])
		expect(screen.encloses(r), "%s: %s is on the screen (%s)" % [label, b.accessibility_name, str(r)])
		expect(b.accessibility_name != "", "%s: %s has a name for a screen reader" % [label, b.name])
		for other in buttons:
			expect(other == b or not other.get_global_rect().grow(-0.5).intersects(r.grow(-0.5)), "%s: %s stands alone" % [label, b.accessibility_name])
	# The words.
	var l: Label = app.sentence
	expect(l.get_visible_line_count() >= l.get_line_count(), "%s: the sentence is whole (%d of %d lines): %s" % [label, l.get_visible_line_count(), l.get_line_count(), l.text])
	var tall: float = l.get_theme_font("font").get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, l.size.x, l.get_theme_font_size("font_size")).y
	expect(tall <= l.size.y + 0.5, "%s: the sentence has the height it needs (%.0f of %.0f): %s" % [label, tall, l.size.y, l.text])
	expect(l.get_theme_font_size("font_size") >= (22 if large else 18), "%s: the sentence is %d px" % [label, l.get_theme_font_size("font_size")])
	var s: Button = app.sign_btn
	var sign_wide: float = s.get_theme_font("font").get_string_size(s.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s.get_theme_font_size("font_size")).x
	expect(not s.clip_text and s.autowrap_mode == TextServer.AUTOWRAP_OFF and sign_wide <= s.size.x - 32.0 + 0.5 and s.get_theme_font_size("font_size") >= 16, "%s: the sign holds its words on one line (%.0f of %.0f at %d px): %s" % [label, sign_wide, s.size.x - 32.0, s.get_theme_font_size("font_size"), s.text])
	var g: Button = app.next_btn
	if g.visible:
		expect(g.get_theme_font_size("font_size") >= 16 and g.get_theme_font("font").get_multiline_string_size(g.text, HORIZONTAL_ALIGNMENT_LEFT, g.size.x - 24.0, g.get_theme_font_size("font_size")).y <= g.size.y, "%s: Next house holds its words" % label)
