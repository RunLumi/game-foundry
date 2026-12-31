extends SceneTree
## The play screen fits the phone (scripts/fit.gd) at 375x600, 375x667, 414x896, 430x932 and 320x568,
## with Larger text off and on, in the states first, mid, large, chosen, hint, empty and win. Nothing
## scrolls; the board's unit is at least Fit.MIN_UNIT; the whole board, the drawer, every visible button
## and the sentence lie inside the screen; every visible button is at least 44 pt both ways (measured on
## the window: the game is stretched to the window, so a design px is window px times the scale) and does
## not overlap the board; the drawer is at least 70 px tall when visible; the sentence and the picture's
## name are not cut. Prints each measurement, then checks=N failures=M; exits 1 on any failure.

const Display = preload("res://scripts/kit/display.gd")
const Fit = preload("res://scripts/fit.gd")
const Save = preload("res://scripts/save.gd")
const I18n = preload("res://scripts/i18n.gd")

const SIZES := [Vector2i(375, 600), Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932), Vector2i(320, 568)]
const STATES := ["first", "mid", "large", "chosen", "hint", "empty", "win"]
const MIN_TOUCH := 44.0
const MIN_DRAWER := 70.0

var checks := 0
var failures := 0
var app = null


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(95.0)
	watchdog.timeout.connect(func() -> void:
		push_error("fit test watchdog")
		quit(1))
	run()


func run() -> void:
	I18n.apply("en")
	var d := Save.defaults()
	d["lang"] = "en"
	Save.write(d)
	Display.clear_saved()
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await _frames(4)
	for large in [false, true]:
		Display.set_large_text(large)
		for size in SIZES:
			root.size = size
			await _frames(3)
			app.rebuild()
			await _frames(2)
			for state in STATES:
				await _check(size, state, large)
	Display.set_large_text(false)
	await _fonts_change()
	app.queue_free()
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Opening the language list gives the fonts other fallbacks. A name drawn with them can get wider and need
## another line; the page must be fitted again, although no text has changed.
func _fonts_change() -> void:
	root.size = Vector2i(375, 667)
	var wide := FontVariation.new()
	wide.base_font = load("res://fonts/Vollkorn-Titles.ttf")
	app.f_title.fallbacks = [wide.base_font] as Array[Font]
	app.title_label.text = "Четырнадцать"  # letters that only the fallback has
	await _frames(6)
	expect(app.title_label.get_line_count() == 1, "fonts change: the name starts on one line")
	wide.spacing_glyph = 12
	app.title_label.text = "Два зонта и кот"
	await _frames(6)
	app.f_title.fallbacks = [wide] as Array[Font]
	await _frames(6)
	var l: Label = app.title_label
	expect(l.get_line_count() > 1, "fonts change: the wider letters need a second line")
	expect(l.get_visible_line_count() >= l.get_line_count(), "fonts change: the name shows all its lines (%d of %d)" % [l.get_visible_line_count(), l.get_line_count()])


func _frames(n: int) -> void:
	for _k in n:
		await process_frame


func _setup(state: String) -> void:
	app.moved = false  # "first" is the real first launch, with its own sentence
	app.qa_mode(state)
	await _frames(4)
	app._fit_page()
	await _frames(2)


## The window points in one design px.
func _scale(size: Vector2i) -> float:
	var vp: Vector2 = app.get_viewport_rect().size
	return minf(float(size.x) / vp.x, float(size.y) / vp.y)


func _check(size: Vector2i, state: String, large: bool) -> void:
	await _setup(state)
	var label := "%dx%d %s large=%s" % [size.x, size.y, state, str(large)]
	var vp: Vector2 = app.get_viewport_rect().size
	var screen := Rect2(Vector2.ZERO, vp)
	var page_h: float = app.margin.get_combined_minimum_size().y
	var unit: float = app.board.unit
	print("%s: page %.0f of %.0f, board unit %.2f px" % [label, page_h, vp.y, unit])
	if state == "large":
		var cell: Vector2 = app._cut["cell"]
		print("%s: smallest cell %.1f window pt" % [label, unit * minf(cell.x, cell.y) * _scale(size)])
	expect(page_h <= vp.y + 0.5, "%s: the page fits without scrolling (%.0f > %.0f)" % [label, page_h, vp.y])
	expect(app.scroll.size.y + 0.5 >= page_h, "%s: the scroll area holds the whole page" % label)
	var bar: VScrollBar = app.scroll.get_v_scroll_bar()
	expect(bar == null or bar.max_value <= bar.page + 0.5, "%s: nothing scrolls" % label)
	expect(unit >= Fit.MIN_UNIT - 0.01, "%s: the board unit is at least %.2f (%.2f)" % [label, Fit.MIN_UNIT, unit])
	var board_rect: Rect2 = app.board.get_global_rect()
	expect(screen.grow(0.5).encloses(board_rect), "%s: the whole board is on the screen (%s)" % [label, str(board_rect)])
	_check_buttons(label, screen, board_rect, _scale(size))
	_check_drawer(label, screen)
	if state == "win":
		expect(app.next_btn.is_visible_in_tree(), "%s: the finished state offers Next picture" % label)
		expect(app.sentence.get_theme_font("font") == app.f_title, "%s: the last line is in the title font" % label)
	_check_text(label, "the sentence", app.sentence, screen)
	_check_text(label, "the picture's name", app.title_label, screen)


func _check_buttons(label: String, screen: Rect2, board_rect: Rect2, scale: float) -> void:
	for b in [app.help_btn, app.menu_btn, app.hint_btn, app.picture_btn, app.shelf_btn, app.next_btn] + app.tabs:
		if not b.is_visible_in_tree():
			continue
		var name: String = b.accessibility_name
		var r: Rect2 = b.get_global_rect()
		var pt: Vector2 = r.size * scale
		expect(pt.x >= MIN_TOUCH - 0.1 and pt.y >= MIN_TOUCH - 0.1, "%s: %s is at least 44 pt (%.1f x %.1f pt)" % [label, name, pt.x, pt.y])
		expect(screen.grow(0.5).encloses(r), "%s: %s is on the screen (%s)" % [label, name, str(r)])
		expect(not board_rect.intersects(r), "%s: %s does not overlap the board" % [label, name])


func _check_drawer(label: String, screen: Rect2) -> void:
	if not app.drawer.is_visible_in_tree():
		return
	var r: Rect2 = app.drawer.get_global_rect()
	expect(screen.grow(0.5).encloses(r), "%s: the drawer is on the screen (%s)" % [label, str(r)])
	expect(r.size.y >= MIN_DRAWER, "%s: the drawer is at least 70 px tall (%.0f)" % [label, r.size.y])


func _check_text(label: String, what: String, l: Label, screen: Rect2) -> void:
	expect(screen.grow(0.5).encloses(l.get_global_rect()), "%s: %s is on the screen" % [label, what])
	var font: Font = l.get_theme_font("font")
	var px: int = l.get_theme_font_size("font_size")
	var needed: Vector2 = font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, l.size.x, px)
	expect(needed.y <= l.size.y + 0.5, "%s: %s is not cut (needs %.0f, label %.0f): %s" % [label, what, needed.y, l.size.y, l.text])
	for word in l.text.split(" ", false):
		var wide := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		expect(wide <= l.size.x + 1.0, "%s: %s: the word %s fits (%.0f of %.0f)" % [label, what, word, wide, l.size.x])
