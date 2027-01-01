extends Control
## The printed page: the grid, the letters, the yellow marker over the chosen place, the red pencil of a hint and the
## date stamp of a finished paper. Draws what main.gd tells it and reports taps; it decides nothing.

signal cell_tapped(cell: int)
signal stepped(by: int)

const Look = preload("res://scripts/kit/skin.gd")
const Display = preload("res://scripts/kit/display.gd")

const WRITE_S := 0.07  # from one letter to the next
const LETTER_S := 0.16
const STAMP_S := 0.30
const SHAKE_S := 0.28
const FLASH_S := 1.3

var pal: Dictionary = {}
var f_print: Font
var f_pen: Font
var f_digit: Font
var still := false

var paper: Dictionary = {}
var letters: Array = []
var printed := {}  # cells printed beforehand
var chosen: Array = []  # cells of the chosen place
var circled: Array = []  # cells of the place a hint means
var stamped := false  # finished
var stamp := ""  # the day on the stamp, or "" when the paper was finished some other day
var digits := false

var _born := {}  # cell -> when its letter begins to appear, in ms
var _flash := -1
var _flash_at := 0
var _shake_at := 0
var _stamp_at := 0
var _sweep_at := 0


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_process(false)


func show_paper(p: Dictionary, now_digits: bool) -> void:
	paper = p
	digits = now_digits
	printed = {}
	for c in p["given"]:
		printed[c] = true
	if p["start"] >= 0:
		for c in p["slots"][p["start"]]:
			printed[c] = true
	letters = []
	_born = {}
	_flash = -1
	stamp = ""
	stamped = false
	queue_redraw()


## The letters to show; new ones are written in the order of `order` (the cells of the word just placed).
func show_letters(now: Array, order: Array = []) -> void:
	if not still:
		var at := Time.get_ticks_msec()
		for k in order.size():
			if letters.size() == now.size() and letters[order[k]] == "" and now[order[k]] != "":
				_born[order[k]] = at + int(k * WRITE_S * 1000.0)
	letters = now
	_wake()


func finish(day: String, fresh: bool) -> void:
	stamp = day
	stamped = true
	_stamp_at = Time.get_ticks_msec() + 650 if fresh and not still else 0
	_sweep_at = Time.get_ticks_msec() if fresh and not still else 0
	_wake()


func refuse(cell: int) -> void:
	_flash = cell
	_flash_at = Time.get_ticks_msec()
	_shake_at = _flash_at if not still else 0
	_wake()


func _wake() -> void:
	queue_redraw()
	set_process(true)


func _process(_delta: float) -> void:
	queue_redraw()
	var now := Time.get_ticks_msec()
	for c in _born.keys():
		if now > _born[c] + LETTER_S * 1000.0:
			_born.erase(c)
	if _flash >= 0 and now > _flash_at + FLASH_S * 1000.0:
		_flash = -1
	if _born.is_empty() and _flash < 0 and now > _stamp_at + STAMP_S * 1000.0 and now > _sweep_at + 1100:
		set_process(false)


# ── input ───────────────────────────────────────────────────────────────────
func _gui_input(e: InputEvent) -> void:
	if paper.is_empty():
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var c := cell_at(e.position)
		if c >= 0:
			cell_tapped.emit(c)
			accept_event()
	elif e.is_action_pressed("ui_right", true) or e.is_action_pressed("ui_down", true):
		stepped.emit(1)
		accept_event()
	elif e.is_action_pressed("ui_left", true) or e.is_action_pressed("ui_up", true):
		stepped.emit(-1)
		accept_event()


## The open square under a finger, or the nearest one when the finger is on a black square or just beside the page.
func cell_at(at: Vector2) -> int:
	var best := -1
	var near := INF
	for c in paper["grid"].length():
		if paper["grid"][c] == "#":
			continue
		var d := rect_of(c).get_center().distance_to(at)
		if d < near:
			near = d
			best = c
	return best if near < cell_px() * 1.2 + 10.0 else -1


# ── geometry ────────────────────────────────────────────────────────────────
func cell_px() -> float:
	return floorf((minf(size.x, size.y) - 6.0) / maxf(1.0, paper.get("n", 5)))


func origin() -> Vector2:
	var side: float = cell_px() * paper.get("n", 5)
	return ((size - Vector2(side, side)) / 2.0).floor()


func rect_of(c: int) -> Rect2:
	var n: int = paper["n"]
	var px := cell_px()
	return Rect2(origin() + Vector2(c % n, c / n) * px, Vector2(px, px))


# ── drawing ─────────────────────────────────────────────────────────────────
func _draw() -> void:
	if paper.is_empty() or pal.is_empty():
		return
	var n: int = paper["n"]
	var px := cell_px()
	var side := px * n
	var o := origin()
	draw_style_box(Look.box(pal["black"], 3, pal["black"], 0, Color(0, 0, 0, 0.22), 9, Vector2(0, 4)), Rect2(o - Vector2(3, 3), Vector2(side + 6, side + 6)))
	for c in n * n:
		if paper["grid"][c] != "#":
			draw_rect(rect_of(c).grow(-0.5), pal["square"])
			if pal["night"] > 0.0:  # dark squares on black need their printed lines
				draw_rect(rect_of(c).grow(-0.5), pal["line"], false, 1.0)
	_marker(chosen)
	_sweep()
	for c in n * n:
		if paper["grid"][c] != "#" and c < letters.size() and letters[c] != "":
			_letter(c, px)
	if _flash >= 0:
		var t := (Time.get_ticks_msec() - _flash_at) / (FLASH_S * 1000.0)
		draw_rect(rect_of(_flash).grow(-1.5), Color(pal["ring"], clampf(2.0 - 2.0 * t, 0.0, 1.0)), false, maxf(3.0, px * 0.09))
	_pencil(circled)
	if stamped:
		_date_stamp()
	if has_focus(true):
		draw_rect(Rect2(o - Vector2(4, 4), Vector2(side + 8, side + 8)), pal["ring"], false, 3.0)


## A felt marker drawn through a place: a little too long, its ends not quite straight.
func _marker(cells: Array) -> void:
	if cells.is_empty():
		return
	var a := rect_of(cells[0])
	var b := rect_of(cells[-1])
	var px := a.size.x
	var box := a.merge(b)
	for c in cells:
		draw_rect(rect_of(c).grow(-0.5), pal["marker"])
	# The pen strokes show inside the colour, and a dark frame says the same without colour.
	var across: bool = cells[1] - cells[0] == 1
	for k in 3:
		var at := px * (0.24 + 0.26 * k)
		var from := box.position + (Vector2(2, at) if across else Vector2(at, 2))
		var to := (Vector2(box.end.x - 2, box.position.y + at + 1.5) if across else Vector2(box.position.x + at + 1.5, box.end.y - 2))
		draw_line(from, to, Color(pal["marker_edge"], 0.28), px * 0.10, true)
	draw_rect(box.grow(-0.5), pal["ink"] if Display.high_contrast or pal["night"] > 0.0 else pal["black"], false, maxf(2.5, px * 0.07))


func _letter(c: int, px: float) -> void:
	var grow := 1.0
	var alpha := 1.0
	if _born.has(c):
		var t: float = (Time.get_ticks_msec() - _born[c]) / (LETTER_S * 1000.0)
		if t < 0.0:
			return
		alpha = clampf(t * 1.6, 0.0, 1.0)
		grow = lerpf(1.35, 1.0, ease(clampf(t, 0.0, 1.0), 0.35))
	var by_hand := not printed.has(c)
	var on: bool = c in chosen
	var font: Font = f_pen if by_hand else (f_digit if digits else f_print)
	var fs := int(px * (0.80 if by_hand else 0.60))
	var ink: Color = pal["letter"] if by_hand else pal["printed"]
	if on:
		ink = Color("#14306B") if by_hand else pal["on_marker"]
	if Display.high_contrast:
		ink = Color.BLACK if on or pal["night"] == 0.0 else Color.WHITE
	var ch: String = letters[c]
	var wide := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var mid := rect_of(c).get_center()
	if _shake_at > 0 and on:
		var s := (Time.get_ticks_msec() - _shake_at) / (SHAKE_S * 1000.0)
		if s < 1.0:
			mid.x += sin(s * TAU * 2.5) * 3.0 * (1.0 - s)
	# A hand never writes a letter twice the same: a fixed tilt for each square.
	var tilt := (float((c * 7919) % 11) - 5.0) * 0.011 if by_hand else 0.0
	draw_set_transform(mid, tilt, Vector2(grow, grow))
	var cap := fs * (0.35 if by_hand else 0.345)
	draw_string(font, Vector2(-wide.x / 2.0, cap), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(ink, alpha))
	draw_set_transform(Vector2.ZERO)


## Red pencil around the place a hint means: one turn and a bit more, not quite closed on itself.
func _pencil(cells: Array) -> void:
	if cells.is_empty():
		return
	var box := rect_of(cells[0]).merge(rect_of(cells[-1])).grow(cell_px() * 0.07)
	var pts := PackedVector2Array()
	var r := box.size / 2.0
	for k in 75:
		var t := TAU * k / 68.0 - 2.4
		var off := 1.0 + 0.010 * sin(t * 3.0) + 0.0006 * k
		# a rounded box rather than an ellipse, so long places are not cut
		var v := Vector2(signf(cos(t)) * pow(absf(cos(t)), 0.34), signf(sin(t)) * pow(absf(sin(t)), 0.34))
		pts.append(box.get_center() + v * r * off)
	var wide := maxf(3.0, cell_px() * 0.085)
	draw_polyline(pts, pal["square"] if pal["night"] == 0.0 else pal["black"], wide + 3.0, true)  # the ring stands out on any ground
	draw_polyline(pts, pal["ring"], wide, true)


## A band of marker colour runs down the finished page once.
func _sweep() -> void:
	if _sweep_at == 0:
		return
	var t := (Time.get_ticks_msec() - _sweep_at) / 1000.0
	var n: int = paper["n"]
	for c in n * n:
		if paper["grid"][c] == "#":
			continue
		var d := t * 2.0 * n - (c / n + c % n)
		if d > 0.0 and d < n * 0.6:
			draw_rect(rect_of(c).grow(-0.5), Color(pal["marker"], sin(d / (n * 0.6) * PI) * 0.9))


## The stamp of a finished paper: a round postmark with a check mark and the day, over the lower corner.
func _date_stamp() -> void:
	var grow := 1.0
	var alpha := 0.92
	if _stamp_at > 0:
		var t := (Time.get_ticks_msec() - _stamp_at) / (STAMP_S * 1000.0)
		if t < 0.0:
			return
		grow = lerpf(1.7, 1.0, ease(clampf(t, 0.0, 1.0), 0.25))
		alpha *= clampf(t * 2.0, 0.0, 1.0)
	var side: float = cell_px() * paper["n"]
	var r := clampf(side * 0.17, 44.0, 70.0)
	var ink := Color(pal["ring"], alpha)
	draw_set_transform(origin() + Vector2(side - r * 0.92, side - r * 0.86), -0.21, Vector2(grow, grow))
	draw_circle(Vector2.ZERO, r, Color(pal["square"], 0.93 * alpha), true, -1.0, true)
	draw_arc(Vector2.ZERO, r - 3.0, 0, TAU, 64, ink, 3.5, true)
	draw_arc(Vector2.ZERO, r - 9.0, 0, TAU, 64, ink, 1.6, true)
	draw_polyline(PackedVector2Array([Vector2(-0.36, -0.20) * r, Vector2(-0.08, 0.08) * r, Vector2(0.42, -0.50) * r]), ink, r * 0.15, true)
	var fs := int(r * 0.36)
	var wide := f_digit.get_string_size(stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f_digit, Vector2(-wide / 2.0, r * 0.56), stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	draw_set_transform(Vector2.ZERO)
