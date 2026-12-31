extends SceneTree
## The play screen fits the phone (scripts/fit.gd) at 375x600, 375x667, 414x896, 430x932 and 320x568,
## with Larger text off and on, for tables 0, 17 and 29 with one and two players, and for the won state
## (qa_mode "win", which adds the third button). Nothing scrolls; the table's square is at least
## Fit.MIN_UNIT; the whole table, every visible button and the sentence lie inside the screen; every
## visible button is at least 44 pt both ways (measured on the window: the game is stretched to the
## window, so a design px is window px times the scale) and does not overlap the table; the sentence's
## text fits its label's height. Prints each measurement, then checks=N failures=M; exits 1 on any failure.

const Display = preload("res://scripts/kit/display.gd")
const Fit = preload("res://scripts/fit.gd")
const Save = preload("res://scripts/save.gd")
const TableView = preload("res://scripts/table_view.gd")
const I18n = preload("res://scripts/i18n.gd")

const SIZES := [Vector2i(375, 600), Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932), Vector2i(320, 568)]
const TABLES := [0, 17, 29]
const MIN_TOUCH := 44.0

var checks := 0
var failures := 0
var app = null


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(170.0)
	watchdog.timeout.connect(func() -> void:
		push_error("fit test watchdog")
		quit(1))
	run()


## Each layout to check: three tables with one and with two players, and the won state.
func _configs() -> Array:
	var out: Array = []
	for t in TABLES:
		out.append({"name": "table %d one player" % t, "table": t, "two": false, "won": false})
		out.append({"name": "table %d two players" % t, "table": t, "two": true, "won": false})
	out.append({"name": "won state", "table": 5, "two": false, "won": true})
	return out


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
			for config in _configs():
				await _check(size, config, large)
	Display.set_large_text(false)
	app.queue_free()
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for _k in n:
		await process_frame


func _setup(config: Dictionary) -> void:
	if config["won"]:
		app.qa_mode("win")
	else:
		app.open_table(int(config["table"]), bool(config["two"]), true)
	await _frames(4)
	app._fit_page()
	await _frames(2)


func _check(size: Vector2i, config: Dictionary, large: bool) -> void:
	await _setup(config)
	var label := "%dx%d %s large=%s" % [size.x, size.y, config["name"], str(large)]
	var page_h: float = app.margin.get_combined_minimum_size().y
	var unit: float = app.view.unit
	print("%s: page %.0f of %.0f, table unit %.2f px" % [label, page_h, size.y, unit])
	# Layout is in design units (the viewport); touch sizes are in window points.
	var vp: Vector2 = app.get_viewport_rect().size
	var scale := minf(float(size.x) / vp.x, float(size.y) / vp.y)
	var screen := Rect2(Vector2.ZERO, vp)
	expect(page_h <= vp.y + 0.5, "%s: the page fits without scrolling (%.0f > %.0f)" % [label, page_h, vp.y])
	expect(app.scroll.size.y + 0.5 >= page_h, "%s: the scroll area holds the whole page" % label)
	var scroll_bar: VScrollBar = app.scroll.get_v_scroll_bar()
	expect(scroll_bar == null or scroll_bar.max_value <= scroll_bar.page + 0.5, "%s: nothing scrolls" % label)
	expect(unit >= Fit.MIN_UNIT - 0.1, "%s: the table's square is at least %.2f px (%.2f)" % [label, Fit.MIN_UNIT, unit])
	var table_rect: Rect2 = app.view.get_global_rect()
	expect(screen.grow(0.5).encloses(table_rect), "%s: the whole table is on the screen (%s)" % [label, str(table_rect)])
	for b in [app.help_btn, app.menu_btn, app.again_btn, app.pier_btn, app.next_btn]:
		if not b.is_visible_in_tree():
			continue
		var name: String = b.accessibility_name
		var r: Rect2 = b.get_global_rect()
		var pt: Vector2 = r.size * scale
		expect(pt.x >= MIN_TOUCH - 0.1 and pt.y >= MIN_TOUCH - 0.1, "%s: %s is at least 44 pt (%.1f x %.1f pt)" % [label, name, pt.x, pt.y])
		expect(screen.grow(0.5).encloses(r), "%s: %s is on the screen" % [label, name])
		expect(not table_rect.intersects(r), "%s: %s does not overlap the table" % [label, name])
	if config["won"]:
		expect(app.next_btn.is_visible_in_tree(), "%s: the won state shows the third button" % label)
	var sentence: Label = app.sentence
	var sr: Rect2 = sentence.get_global_rect()
	expect(screen.grow(0.5).encloses(sr), "%s: the sentence is on the screen" % label)
	var font: Font = sentence.get_theme_font("font")
	var px: int = sentence.get_theme_font_size("font_size")
	var needed: float = font.get_multiline_string_size(sentence.text, HORIZONTAL_ALIGNMENT_LEFT, sentence.size.x, px).y
	expect(needed <= sentence.size.y + 0.5, "%s: the sentence is not cut (needs %.0f, label %.0f): %s" % [label, needed, sentence.size.y, sentence.text])
