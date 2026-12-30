extends SceneTree
## The play screen at 375x600, 375x667 and 414x896, with Larger text off and on, on a knot, a
## small-table game and a full-table game: the page fits without scrolling, the board is a square of
## at least the least side fit.gd allows, and every action button is at least 44 px and on screen.
## Prints each measurement. Prints checks=N failures=M; exits 1 on any failure.

const Display = preload("res://scripts/kit/display.gd")
const Fit = preload("res://scripts/fit.gd")

const SIZES := [Vector2i(375, 600), Vector2i(375, 667), Vector2i(414, 896)]
const MODES := ["knot", "small", "full"]

var checks := 0
var failures := 0
var app = null


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)


func _initialize() -> void:
	run()


func run() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await _frames()
	for large in [false, true]:
		Display.set_large_text(large)
		for size in SIZES:
			for mode in MODES:
				await _check(size, mode, large)
	Display.set_large_text(false)
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _frames() -> void:
	for _k in 3:
		await process_frame


func _check(size: Vector2i, mode: String, large: bool) -> void:
	root.size = size
	await _frames()
	if mode == "knot":
		app.data["mode"] = "position"
		app.data["pos"] = 0
		app.pos_index = 0
		app.pos_play.open(0)
	else:
		app.data["small"] = mode == "small"
		app.new_game()
	app.rebuild()
	await _frames()
	app._fit_page()
	await _frames()
	var label := "%dx%d %s large=%s" % [size.x, size.y, mode, str(large)]
	var page_h: float = app.margin.get_combined_minimum_size().y
	var side: float = app.board.custom_minimum_size.x
	var n := int(app.st["n"])
	print("%s: page %.0f of %d, board %.0f (%.0f a square of %d)" % [label, page_h, size.y, side, (side - 12.0) / n, n])
	expect(page_h <= size.y + 0.5, "%s: the page fits without scrolling (%.0f > %d)" % [label, page_h, size.y])
	expect(absf(app.board.custom_minimum_size.x - app.board.custom_minimum_size.y) < 0.5, "%s: the board is square" % label)
	expect(side >= Fit.hard_min(n) - 0.5, "%s: the board keeps its least side" % label)
	if side < Fit.min_side(n) - 0.5:
		print("%s: board below the preferred %d points a square (%.0f)" % [label, 56 if n <= 5 else 36, (side - 12.0) / n])
	for b in [app.undo_btn, app.mid_btn, app.last_btn, app.play_btn]:
		if not b.is_visible_in_tree():
			continue
		expect(b.size.y >= 43.5, "%s: %s is at least 44 px tall (%.0f)" % [label, b.accessibility_name, b.size.y])
		expect(b.get_global_rect().end.x <= size.x + 0.5 and b.get_global_rect().position.x >= -0.5, "%s: %s is on the screen" % [label, b.accessibility_name])
	var scroll_bar: VScrollBar = app.scroll.get_v_scroll_bar()
	expect(scroll_bar == null or not scroll_bar.is_visible_in_tree() or scroll_bar.max_value <= scroll_bar.page + 0.5, "%s: nothing scrolls" % label)
