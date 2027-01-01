extends SceneTree
## The play screen fits the phone at four sizes (320x568, 375x667, 414x896, 430x932), Larger text off and on,
## on the first map and on maps of the last parish (seven by eight), empty, half laid and finished: no visible
## control passes the edge of the screen, nothing scrolls, the land lies whole inside its part of the screen,
## every square is a target of at least 44 pt, squares overlap neither each other nor the strip nor the foot,
## the other buttons are at least 44 pt, and the sentence is whole, also the longest the clerk can say. Sizes
## are in points of the phone: the canvas is 375 wide and is scaled to it. Prints the smallest square and the
## smallest other button found at each size, then checks=N failures=M.

const Display = preload("res://scripts/kit/display.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Parish = preload("res://scripts/parish.gd")
const Save = preload("res://scripts/save.gd")
const Clerk = preload("res://scripts/clerk.gd")
const Layout = preload("res://scripts/layout.gd")

const SIZES := [Vector2i(320, 568), Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932)]
## [map, stretches of its road already laid]: the first map and the largest, empty, begun and finished.
const STATES := [[0, 0], [0, 5], [0, 999], [179, 0], [179, 999], [170, 22], [150, 0], [149, 999]]
const SQUARE_PT := 44.0
const BUTTON_PT := 44.0

var checks := 0
var failures := 0
var app = null
var least_square := {}  # size -> [points, map, larger text]
var least_button := {}  # size -> [points, name]
var least_page := {}  # size -> [points, page and name]
var least_number := 999  # the smallest milestone number drawn, in px of the canvas


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func() -> void:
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
	expect(Parish.board(179).w == 7 and Parish.board(179).h == 8 and Parish.board(150).w == 7 and Parish.board(0).w == 4, "the first map is four by four, the maps of the last parish seven by eight")
	var most := 0
	for i in Parish.count():
		most = maxi(most, Parish.board(i).w * Parish.board(i).h)
	expect(most == 56, "no map has more squares than seven by eight (%d)" % most)
	for large in [false, true]:
		Display.set_large_text(large)
		for size in SIZES:
			root.size = size
			await _frames(2)
			for state in STATES:
				QaStage.stage(app, state[0], state[1])
				await _frames(4)
				_check(size, state[0], large)
			for mode in ["astray", "hint", "trouble"]:
				app.qa_mode(mode)
				await _frames(3)
				_check(size, app.index, large, mode)
			# the menu, the parish map, the help page and the languages: every control on them
			for page_name in ["menu", "maps", "help", "languages"]:
				if page_name == "languages":
					app.pages.open_languages()
				else:
					app.qa_mode(page_name)
				await _frames(4)
				_check_page(size, large, page_name)
				app.pages.close()
			# every sentence the clerk can say, on the largest map
			QaStage.stage(app, 179, 3)
			var said: Array = [Clerk.COACH_DRAG, Clerk.COACH_RING, Clerk.COACH_STONE, Clerk.HOME_HELPED, Clerk.WRONG, Clerk.CHOSEN]
			said.append_array(Clerk.TROUBLE.values())
			said.append_array(Clerk.REASONS.values())
			for line in said:
				app.status.text = line
				Layout.fit(app)
				await _frames(2)
				_check_words(size, large, "saying \"%s\"" % String(line).left(24))
				expect(app.field_map.cell * _scale(size) >= SQUARE_PT - 0.1, "%dx%d%s: the squares stay at least 44 pt (%.1f, sentence %.0f high) while the clerk says: %s" % [size.x, size.y, " larger text" if large else "", app.field_map.cell * _scale(size), app.status.size.y, line])
	Display.set_large_text(false)
	app.queue_free()
	Save.write(Save.defaults())
	Display.clear_saved()
	for size in SIZES:
		var w: Array = least_square.get(size, [0.0, -1, false])
		var b: Array = least_button.get(size, [0.0, ""])
		var pg: Array = least_page.get(size, [0.0, ""])
		print("%dx%d: smallest square %.1f pt (map %d%s), smallest other button %.1f pt (%s), smallest control on a page %.1f pt (%s)" % [size.x, size.y, w[0], w[1], ", larger text" if w[2] else "", b[0], b[1], pg[0], pg[1]])
	print("smallest milestone number: %d px on the canvas (375 wide)" % least_number)
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for _k in n:
		await process_frame


func _scale(size: Vector2i) -> float:
	var vp: Vector2 = app.get_viewport_rect().size
	return minf(size.x / vp.x, size.y / vp.y)


func _check(size: Vector2i, map: int, large: bool, what: String = "") -> void:
	var label := "%dx%d map %d%s%s%s" % [size.x, size.y, map, " finished" if app.done else " with %d laid" % app.laid(), " " + what if what != "" else "", " larger text" if large else ""]
	var vp: Vector2 = app.get_viewport_rect().size
	var screen := Rect2(Vector2.ZERO, vp).grow(0.5)
	var scale := _scale(size)
	expect(absf(vp.x * scale - size.x) < 1.0 and absf(vp.y * scale - size.y) < 1.0, "%s: the canvas fills the phone (%s at %.3f)" % [label, str(vp), scale])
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
	# The land and its squares.
	var v = app.field_map
	var strip: Rect2 = (app.frame.find_child("Strip", true, false) as Control).get_global_rect()
	var foot: Rect2 = (app.frame.find_child("Foot", true, false) as Control).get_global_rect()
	var view: Rect2 = v.get_global_rect()
	expect(strip.end.y <= view.position.y + 0.5 and view.end.y <= foot.position.y + 0.5 and view.size.y > 100.0, "%s: strip, land and foot stand one under the other" % label)
	expect(absf(foot.end.y - vp.y) < 1.0 and absf(strip.position.y) < 1.0, "%s: the strip is at the top and the foot at the lower edge" % label)
	var land := Rect2(v.origin, Vector2(v.board.w, v.board.h) * v.cell).grow(v.cell * v.RIM)
	expect(Rect2(Vector2.ZERO, v.size).grow(0.5).encloses(land), "%s: the land with its outer hedge lies inside its part of the screen (%s in %s)" % [label, str(land), str(v.size)])
	expect(v.buttons.size() == v.board.w * v.board.h, "%s: every square is a button" % label)
	var smallest := 1e9
	for b in v.buttons:
		var r: Rect2 = b.get_global_rect()
		smallest = minf(smallest, minf(r.size.x, r.size.y) * scale)
		expect(view.grow(0.5).encloses(r), "%s: %s is inside the land's part of the screen (%s in %s)" % [label, b.accessibility_name, str(r), str(view)])
		expect(not r.grow(-0.5).intersects(strip) and not r.grow(-0.5).intersects(foot), "%s: %s touches neither the strip nor the foot" % [label, b.accessibility_name])
		expect(b.accessibility_name != "", "%s: a square has its spoken name" % label)
	expect(smallest >= SQUARE_PT - 0.1, "%s: every square is at least %.0f pt (the smallest is %.1f)" % [label, SQUARE_PT, smallest])
	if not least_square.has(size) or smallest < least_square[size][0]:
		least_square[size] = [smallest, map, large]
	for i in v.buttons.size():
		for j in [i + 1, i + v.board.w]:
			if j < v.buttons.size() and (j != i + 1 or j % v.board.w != 0):
				expect(not v.buttons[i].get_global_rect().grow(-0.5).intersects(v.buttons[j].get_global_rect().grow(-0.5)), "%s: squares %d and %d do not overlap" % [label, i, j])
		expect((v.buttons[i].get_global_rect().get_center() - (view.position + v.middle(i))).length() < 0.5, "%s: square %d has its button where it is drawn" % [label, i])
	# A milestone's number can be read: at least 16 px on the canvas, a fifth larger with Larger text, and inside its stone.
	expect(v.number_px() >= (19 if large else 16) and v.number_px() <= v.cell * 0.37 * (1.18 if large else 1.0) + 1.0, "%s: a milestone's number is at least %d px and fits its stone (%d, stone %.1f)" % [label, 19 if large else 16, v.number_px(), v.cell * 0.37 * (1.18 if large else 1.0)])
	least_number = mini(least_number, v.number_px())
	# The other buttons.
	var buttons: Array = [app.place_btn, app.help_btn, app.undo_btn, app.hint_btn, app.again_btn, app.next_btn].filter(func(b: Button) -> bool: return b.visible)
	expect(buttons.size() == (4 if app.done else 5), "%s: the buttons of this state are shown (%d)" % [label, buttons.size()])
	for b in buttons:
		var r: Rect2 = b.get_global_rect()
		var pt := minf(r.size.x, r.size.y) * scale
		if not least_button.has(size) or pt < least_button[size][0]:
			least_button[size] = [pt, b.accessibility_name]
		expect(pt >= BUTTON_PT - 0.1, "%s: %s is at least 44 pt (%.1f x %.1f)" % [label, b.accessibility_name, r.size.x * scale, r.size.y * scale])
		expect(screen.encloses(r), "%s: %s is on the screen (%s)" % [label, b.accessibility_name, str(r)])
		expect(b.accessibility_name != "", "%s: %s has a name for a screen reader" % [label, b.name])
		expect(not r.grow(-0.5).intersects(view), "%s: %s is clear of the land" % [label, b.accessibility_name])
		for other in buttons:
			expect(other == b or not other.get_global_rect().grow(-0.5).intersects(r.grow(-0.5)), "%s: %s stands alone" % [label, b.accessibility_name])
	_check_words(size, large, label)


## Every control of an open page is at least 44 pt on this phone and does not pass its sides.
func _check_page(size: Vector2i, large: bool, page_name: String) -> void:
	var label := "%dx%d%s %s page" % [size.x, size.y, " larger text" if large else "", page_name]
	var scale := _scale(size)
	var wide: float = app.get_viewport_rect().size.x
	var seen := 0
	for node in app.page_layer.find_children("*", "BaseButton", true, false):
		var c := node as BaseButton
		if not c.is_visible_in_tree() or c.disabled:
			continue
		seen += 1
		var pt := minf(c.size.x, c.size.y) * scale
		if not least_page.has(size) or pt < least_page[size][0]:
			least_page[size] = [pt, "%s, %s" % [page_name, c.name]]
		expect(pt >= BUTTON_PT - 0.1, "%s: %s is at least 44 pt (%.1f x %.1f)" % [label, c.name, c.size.x * scale, c.size.y * scale])
		expect(c.get_global_rect().position.x >= -0.5 and c.get_global_rect().end.x <= wide + 0.5, "%s: %s stays between the sides of the screen" % [label, c.name])
	expect(seen >= 2, "%s: its controls were measured (%d)" % [label, seen])
	for sc in app.page_layer.find_children("*", "ScrollContainer", true, false):
		expect(not (sc as ScrollContainer).get_h_scroll_bar().visible, "%s: does not scroll sideways" % label)


func _check_words(size: Vector2i, large: bool, label: String) -> void:
	if not label.begins_with("%d" % size.x):
		label = "%dx%d%s %s" % [size.x, size.y, " larger text" if large else "", label]
	var l: Label = app.status
	expect(l.get_visible_line_count() >= l.get_line_count(), "%s: the sentence is whole (%d of %d lines): %s" % [label, l.get_visible_line_count(), l.get_line_count(), l.text])
	var tall: float = l.get_theme_font("font").get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, l.size.x, l.get_theme_font_size("font_size")).y
	expect(tall <= l.size.y + 0.5, "%s: the sentence has the height it needs (%.0f of %.0f): %s" % [label, tall, l.size.y, l.text])
	expect(l.get_theme_font_size("font_size") >= (22 if large else 18), "%s: the sentence is %d px" % [label, l.get_theme_font_size("font_size")])
	var foot: Rect2 = (app.frame.find_child("Foot", true, false) as Control).get_global_rect()
	expect(foot.end.y <= app.get_viewport_rect().size.y + 0.5 and app.frame.get_combined_minimum_size().y <= app.get_viewport_rect().size.y + 0.5, "%s: the foot stays on the screen" % label)
	var s: Button = app.place_btn
	var box := s.get_theme_stylebox("normal")
	var name_wide: float = s.get_theme_font("font").get_string_size(s.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s.get_theme_font_size("font_size")).x
	expect(not s.clip_text and s.autowrap_mode == TextServer.AUTOWRAP_OFF and name_wide <= s.size.x - box.get_margin(SIDE_LEFT) - box.get_margin(SIDE_RIGHT) + 0.5 and s.get_theme_font_size("font_size") >= 16, "%s: the name of the map is on one line (%.0f of %.0f at %d px): %s" % [label, name_wide, s.size.x - box.get_margin(SIDE_LEFT) - box.get_margin(SIDE_RIGHT), s.get_theme_font_size("font_size"), s.text])
	var g: Button = app.next_btn
	if g.visible:
		expect(g.get_theme_font_size("font_size") >= 16 and g.get_theme_font("font").get_multiline_string_size(g.text, HORIZONTAL_ALIGNMENT_LEFT, g.size.x - 24.0, g.get_theme_font_size("font_size")).y <= g.size.y, "%s: Next field map holds its words" % label)
