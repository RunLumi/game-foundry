extends SceneTree
## The play screen fits the phone (scripts/fit.gd): at 375x600, 375x667, 414x896 and 430x932, with
## Larger text off and on, for the first room of each size (4x4, 4x5, 5x5, 4x6, 5x6) and for the last
## room: nothing scrolls, the board's square is at least Fit.MIN_UNIT (Fit.HARD_UNIT with Larger text),
## every visible piece and every button is inside the screen and at least 44 px in both directions, and
## no button overlaps the board. Prints each measurement, then checks=N failures=M; exits 1 on any failure.

const Display = preload("res://scripts/kit/display.gd")
const Fit = preload("res://scripts/fit.gd")
const Save = preload("res://scripts/save.gd")
const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")

const SIZES := [Vector2i(375, 600), Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932)]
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
	var watchdog := create_timer(150.0)
	watchdog.timeout.connect(func() -> void:
		push_error("fit test watchdog")
		quit(1))
	run()


## The rooms to check: the first room of each board size that exists, and the last room.
func _rooms() -> Array:
	var out: Array = []
	var seen := {}
	for i in R.count():
		var r: Dictionary = R.room(i)
		var key := "%dx%d" % [r["w"], r["h"]]
		if not seen.has(key):
			seen[key] = true
			out.append(i)
	out.append(R.count() - 1)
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
			for i in _rooms():
				await _check(size, i, large)
	Display.set_large_text(false)
	app.queue_free()
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for _k in n:
		await process_frame


func _check(size: Vector2i, i: int, large: bool) -> void:
	root.size = size
	await _frames(3)
	app.rebuild()
	await _frames(2)
	app.open_room(i, true)
	await _frames(4)
	app._fit_page()
	await _frames(2)
	var label := "%dx%d room %d (%dx%d) large=%s" % [size.x, size.y, i, R.room(i)["w"], R.room(i)["h"], str(large)]
	var page_h: float = app.margin.get_combined_minimum_size().y
	var unit: float = app.board.unit
	print("%s: page %.0f of %d, file %.1f px" % [label, page_h, size.y, unit])
	var screen := Rect2(Vector2.ZERO, Vector2(size))
	expect(page_h <= size.y + 0.5, "%s: the page fits without scrolling (%.0f > %d)" % [label, page_h, size.y])
	expect(app.scroll.size.y + 0.5 >= page_h, "%s: the scroll area holds the whole page" % label)
	var scroll_bar: VScrollBar = app.scroll.get_v_scroll_bar()
	expect(scroll_bar == null or scroll_bar.max_value <= scroll_bar.page + 0.5, "%s: nothing scrolls" % label)
	var floor_min: float = Fit.HARD_UNIT if large else Fit.MIN_UNIT
	expect(unit >= floor_min - 0.1, "%s: the board's square is at least %.0f px (%.1f)" % [label, floor_min, unit])
	var board_rect: Rect2 = app.board.get_global_rect()
	for p in app.board.pieces:
		if not p.is_visible_in_tree():
			continue
		var r: Rect2 = p.get_global_rect()
		expect(screen.grow(0.5).encloses(r), "%s: piece %s is on the screen" % [label, p.accessibility_name])
		expect(r.size.x >= MIN_TOUCH - 0.1 and r.size.y >= MIN_TOUCH - 0.1, "%s: piece %s is at least 44 px (%.0f x %.0f)" % [label, p.accessibility_name, r.size.x, r.size.y])
	for b in [app.help_btn, app.menu_btn, app.undo_btn, app.hint_btn, app.next_btn]:
		if not b.is_visible_in_tree():
			continue
		var name: String = b.accessibility_name
		var r: Rect2 = b.get_global_rect()
		expect(r.size.x >= MIN_TOUCH - 0.1 and r.size.y >= MIN_TOUCH - 0.1, "%s: %s is at least 44 px (%.0f x %.0f)" % [label, name, r.size.x, r.size.y])
		expect(screen.grow(0.5).encloses(r), "%s: %s is on the screen" % [label, name])
		if b != app.help_btn and b != app.menu_btn:
			expect(not board_rect.intersects(r), "%s: %s does not overlap the board" % [label, name])
