extends Control
## Draws one house front and takes the presses. Every window is a real button (focus, screen reader, a touch
## target as large as the square); the house, its roof, the shutters and the flower pots are drawn here.
## A lit window is open, with curtains; a dark one has its shutters closed: the two differ in shape, not only colour.

const Lights = preload("res://scripts/lights.gd")
const Look = preload("res://scripts/kit/skin.gd")

signal pressed_at(i: int)

const CHANGE_S := 0.16
const MOST_CELL := 80.0
const SIDE := 14.0
const GROUND := 10.0
const SKY := 22.0  # kept free above the highest roof, for the moon

var pal: Dictionary = {}
var number_font: Font
var front: Dictionary = {}
var index := 0
var lit := 0
var marks := 0
var ring := -1
var solved := false
var held := -1  # the window under the finger: what it would switch is outlined
var buttons: Array[Button] = []
var cell := 48.0
var origin := Vector2.ZERO
var moon := 0.0  # 0..1, comes out when the house sleeps
var _was := 0
var _t := 1.0
var _tops: Array = []
var _box := StyleBoxFlat.new()


func _ready() -> void:
	resized.connect(_layout)
	set_process(false)


func open(house: Dictionary, i: int) -> void:
	for b in buttons:
		remove_child(b)
		b.queue_free()
	buttons.clear()
	front = house["front"]
	index = i
	held = -1
	_t = 1.0
	_tops.clear()
	for x in int(front["w"]):
		var top := int(front["h"])
		for c in front["cells"]:
			if c.x == x:
				top = mini(top, c.y)
		_tops.append(top)
	var clear := StyleBoxEmpty.new()
	for k in int(front["n"]):
		var b := Button.new()
		for s in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(s, clear)
		b.add_theme_stylebox_override("focus", Look.focus_ring(pal["ring"], 8))
		b.button_down.connect(func() -> void:
			held = k
			queue_redraw())
		b.button_up.connect(func() -> void:
			held = -1
			queue_redraw())
		b.pressed.connect(func() -> void: pressed_at.emit(k))
		add_child(b)
		buttons.append(b)
	_layout()


func _layout() -> void:
	if front.is_empty():
		return
	var w := float(front["w"])
	var h := float(front["h"])
	cell = floorf(minf(MOST_CELL, minf((size.x - 2.0 * SIDE) / (w + 0.3), (size.y - GROUND - SKY) / (h + 0.75))))
	origin = Vector2(floorf((size.x - w * cell) / 2.0), floorf(size.y - GROUND - h * cell - cell * 0.1))
	for k in buttons.size():
		var c: Vector2i = front["cells"][k]
		buttons[k].position = origin + Vector2(c) * cell
		buttons[k].size = Vector2(cell, cell)
	queue_redraw()


func show_state(now_lit: int, now_marks: int, now_ring: int, now_solved: bool, moving: bool) -> void:
	if moving and now_lit != lit:
		_was = lit
		_t = 0.0
		set_process(true)
	elif not moving:
		_t = 1.0
	if now_solved and not solved and moving:
		moon = 0.0
		create_tween().tween_method(_set_moon, 0.0, 1.0, 0.7).set_delay(0.15)
	elif now_solved != solved or not moving:
		moon = 1.0 if now_solved else 0.0
	lit = now_lit
	marks = now_marks
	ring = now_ring
	solved = now_solved
	queue_redraw()


func _process(delta: float) -> void:
	_t = minf(1.0, _t + delta / CHANGE_S)
	queue_redraw()
	if _t >= 1.0:
		set_process(false)


func _set_moon(v: float) -> void:
	moon = v
	queue_redraw()


func _rr(r: Rect2, fill: Color, radius: float) -> void:
	_box.bg_color = fill
	_box.set_corner_radius_all(int(radius))
	_box.anti_aliasing = true
	draw_style_box(_box, r)


func _draw() -> void:
	if front.is_empty() or pal.is_empty():
		return
	var w := int(front["w"])
	var h := int(front["h"])
	var base := origin.y + h * cell + cell * 0.1
	_neighbours(base)
	var pad := cell * 0.15
	# walls, column by column
	for x in w:
		var left := origin.x + x * cell - (pad if x == 0 else 0.0)
		var right := origin.x + (x + 1) * cell + (pad if x == w - 1 else 0.0)
		var top: float = origin.y + float(_tops[x]) * cell - cell * 0.12
		draw_rect(Rect2(left, top, right - left, base - top), pal["wall"])
	_bricks(w, h, base)
	# roofs: one over every run of columns of the same height
	var x0 := 0
	while x0 < w:
		var x1 := x0
		while x1 + 1 < w and _tops[x1 + 1] == _tops[x0]:
			x1 += 1
		_roof(x0, x1, w)
		x0 = x1 + 1
	# what stands in each square
	var numbered := false
	for y in h:
		for x in w:
			if y < int(_tops[x]):
				continue
			var r := Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell))
			var at := Vector2i(x, y)
			if front["at"].has(at):
				_window(r, int(front["at"][at]))
			elif y == h - 1:
				_door(r, not numbered)
				numbered = true
			else:
				_blind(r)
	if moon > 0.0:
		_moon()
	draw_rect(Rect2(0, base, size.x, size.y - base), pal["ground"])
	draw_rect(Rect2(0, base, size.x, 3), pal["kerb"])
	# what the held window would switch, and the hint, over everything
	if held >= 0 and not solved:
		for c in Lights.around(front, front["cells"][held]):
			draw_rect(Rect2(origin + Vector2(c) * cell, Vector2(cell, cell)).grow(-cell * 0.07), pal["ring"], false, 2.0)
	if ring >= 0 and ring < buttons.size():
		var rr := Rect2(origin + Vector2(front["cells"][ring]) * cell, Vector2(cell, cell)).grow(-cell * 0.04)
		draw_rect(rr, pal["frame"], false, 7.0)
		draw_rect(rr, pal["ring"], false, 4.0)
		draw_dashed_line(rr.position, Vector2(rr.end.x, rr.position.y), pal["main"], 4.0, 8.0)
		draw_dashed_line(Vector2(rr.position.x, rr.end.y), rr.end, pal["main"], 4.0, 8.0)
		draw_dashed_line(rr.position, Vector2(rr.position.x, rr.end.y), pal["main"], 4.0, 8.0)
		draw_dashed_line(Vector2(rr.end.x, rr.position.y), rr.end, pal["main"], 4.0, 8.0)


func _neighbours(base: float) -> void:
	var far: Color = pal["far"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + index
	var x := -20.0
	while x < size.x:
		var wide := rng.randf_range(54.0, 96.0)
		var tall := rng.randf_range(0.28, 0.5) * (base - 8.0)
		draw_rect(Rect2(x, base - tall, wide, tall), far)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 4, base - tall), Vector2(x + wide * 0.5, base - tall - wide * 0.3), Vector2(x + wide + 4, base - tall)]), far)
		x += wide + rng.randf_range(2.0, 10.0)


## Where the moon stands when it is out: over the right-hand edge of the house, clear of the roof below it.
func moon_rect() -> Rect2:
	var w := int(front["w"])
	var roof: float = origin.y + float(_tops[w - 1]) * cell - cell * 0.54
	var r := clampf((roof - 6.0) / 2.0, 8.0, 17.0)
	var c := Vector2(minf(size.x - r - 8.0, origin.x + w * cell - r), maxf(r + 2.0, roof - r - 4.0))
	return Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)


func _moon() -> void:
	var at := moon_rect()
	var r := at.size.x / 2.0
	var c := at.get_center() + Vector2(0, (1.0 - moon) * 10.0)
	var col: Color = pal["moon"]
	col.a = moon
	draw_circle(c, r, col)
	var sky: Color = pal["sky_top"].lerp(pal["sky_low"], 0.25)
	sky.a = moon
	draw_circle(c + Vector2(r * 0.45, -r * 0.3), r * 0.82, sky)


func _bricks(w: int, h: int, base: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + index * 13
	var line: Color = pal["wall_line"]
	for _k in 5 * w:
		var x := rng.randi_range(0, w - 1)
		var top: float = origin.y + float(_tops[x]) * cell
		var y := rng.randf_range(top, base - 6.0)
		var xx := origin.x + x * cell + rng.randf_range(-0.05, 0.75) * cell
		draw_line(Vector2(xx, y), Vector2(xx + cell * 0.2, y), line, 2.0)
	var _unused := h


func _roof(x0: int, x1: int, w: int) -> void:
	var over := cell * 0.24
	var y: float = origin.y + float(_tops[x0]) * cell - cell * 0.12
	var l := origin.x + x0 * cell - (over if x0 == 0 else over * 0.4)
	var r := origin.x + (x1 + 1) * cell + (over if x1 == w - 1 else over * 0.4)
	var rise := cell * 0.42
	var slope := minf(cell * 0.55, (r - l) * 0.3)
	draw_colored_polygon(PackedVector2Array([Vector2(l, y), Vector2(l + slope, y - rise), Vector2(r - slope, y - rise), Vector2(r, y)]), pal["roof"])
	draw_rect(Rect2(l, y - 2.0, r - l, cell * 0.1), pal["roof"])
	if (x0 + index) % 2 == 0 and r - l > cell * 1.4:
		var cx := l + slope + cell * 0.2
		draw_rect(Rect2(cx, y - rise - cell * 0.22, cell * 0.22, cell * 0.3), pal["roof"])
		draw_rect(Rect2(cx - 2.0, y - rise - cell * 0.26, cell * 0.22 + 4.0, cell * 0.07), pal["roof"])


func _window(r: Rect2, i: int) -> void:
	var on := bool(lit >> i & 1)
	var was := bool(_was >> i & 1)
	var t := _t if on != was and _t < 1.0 else 1.0
	var f := r.grow(-cell * 0.15)
	var glow := t if on else (1.0 - t if on != was and _t < 1.0 else 0.0)
	if glow > 0.0:
		var g: Color = pal["glow"]
		g.a = 0.28 * glow
		_rr(f.grow(cell * 0.11), g, cell * 0.16)
	_rr(f, pal["frame"], cell * 0.09)
	var pane := f.grow(-maxf(2.0, cell * 0.05))
	var from: Color = pal["lit"] if was else pal["dark"]
	var to: Color = pal["lit"] if on else pal["dark"]
	_rr(pane, from.lerp(to, t), cell * 0.05)
	if on:
		var cur: Color = pal["curtain"]
		cur.a = t
		draw_colored_polygon(PackedVector2Array([pane.position, pane.position + Vector2(pane.size.x * 0.4, 0), pane.position + Vector2(0, pane.size.y * 0.62)]), cur)
		draw_colored_polygon(PackedVector2Array([Vector2(pane.end.x, pane.position.y), Vector2(pane.end.x - pane.size.x * 0.4, pane.position.y), Vector2(pane.end.x, pane.position.y + pane.size.y * 0.62)]), cur)
		var bar: Color = pal["frame"]
		bar.a = t
		draw_line(Vector2(pane.get_center().x, pane.position.y), Vector2(pane.get_center().x, pane.end.y), bar, 2.0)
		draw_line(Vector2(pane.position.x, pane.get_center().y), Vector2(pane.end.x, pane.get_center().y), bar, 2.0)
	else:
		var slat: Color = pal["slat"]
		slat.a = t
		for k in 5:
			var y := pane.position.y + pane.size.y * (k + 0.5) / 5.0
			draw_line(Vector2(pane.position.x + 3, y), Vector2(pane.end.x - 3, y), slat, maxf(2.0, cell * 0.045))
		var gap: Color = pal["frame"]
		gap.a = t
		draw_line(Vector2(pane.get_center().x, pane.position.y), Vector2(pane.get_center().x, pane.end.y), gap, 2.0)
	var sill := Rect2(f.position.x - cell * 0.05, f.end.y - 1.0, f.size.x + cell * 0.1, maxf(3.0, cell * 0.07))
	draw_rect(sill, pal["sill"])
	if marks >> i & 1:
		_pot(Vector2(f.get_center().x, sill.position.y))


## A flower pot on the sill: this window has been pressed.
func _pot(foot: Vector2) -> void:
	var u := cell * 0.11
	draw_circle(foot + Vector2(-u * 0.9, -u * 2.3), u * 0.62, pal["frame"])
	draw_circle(foot + Vector2(u * 0.9, -u * 2.3), u * 0.62, pal["frame"])
	draw_circle(foot + Vector2(0, -u * 3.0), u * 0.7, pal["frame"])
	draw_circle(foot + Vector2(-u * 0.9, -u * 2.3), u * 0.46, pal["bloom"])
	draw_circle(foot + Vector2(u * 0.9, -u * 2.3), u * 0.46, pal["bloom"])
	draw_circle(foot + Vector2(0, -u * 3.0), u * 0.54, pal["bloom"])
	draw_colored_polygon(PackedVector2Array([foot + Vector2(-u * 1.25, -u * 1.75), foot + Vector2(u * 1.25, -u * 1.75), foot + Vector2(u * 0.85, 0), foot + Vector2(-u * 0.85, 0)]), pal["frame"])
	draw_colored_polygon(PackedVector2Array([foot + Vector2(-u * 1.0, -u * 1.55), foot + Vector2(u * 1.0, -u * 1.55), foot + Vector2(u * 0.68, -u * 0.18), foot + Vector2(-u * 0.68, -u * 0.18)]), pal["pot"])


func _door(r: Rect2, with_number: bool) -> void:
	var d := Rect2(r.position.x + cell * 0.22, r.position.y + cell * 0.14, cell * 0.56, cell * 0.96)
	_rr(Rect2(d.position - Vector2(3, 3), d.size + Vector2(6, 3)), pal["frame"], cell * 0.26)
	draw_rect(Rect2(d.position.x - 3, d.position.y + d.size.y * 0.4, d.size.x + 6, d.size.y * 0.6), pal["frame"])
	_rr(d, pal["door"], cell * 0.22)
	draw_rect(Rect2(d.position.x, d.position.y + d.size.y * 0.4, d.size.x, d.size.y * 0.6), pal["door"])
	draw_circle(Vector2(d.end.x - cell * 0.1, d.position.y + d.size.y * 0.58), maxf(2.0, cell * 0.035), pal["lit"])
	if number_font != null and with_number:
		var text := str(index % 30 + 1)
		var px := int(maxf(12.0, cell * 0.24))
		var wide := number_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(number_font, Vector2(d.get_center().x - wide / 2.0, d.position.y + d.size.y * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, pal["sill"])


## A window that was bricked up long ago: wall, with the outline still showing.
func _blind(r: Rect2) -> void:
	var f := r.grow(-cell * 0.17)
	draw_rect(f, pal["wall_line"], false, 2.0)
	for k in 3:
		var y := f.position.y + f.size.y * (k + 1) / 4.0
		draw_line(Vector2(f.position.x, y), Vector2(f.end.x, y), pal["wall_line"], 2.0)
