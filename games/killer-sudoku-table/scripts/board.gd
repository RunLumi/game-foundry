extends Control
## The 9x9 table, drawn in one control. Every cage is one piece of inlaid wood with its total in
## the top-left square (16 px or larger); dark seams part the pieces and brass strips the boxes,
## so nothing relies on color alone. The square you are on is yellow with a heavy frame; a wrong
## number has a slash. A tap selects a square; a finger drawn along a row, a column or across a
## box measures it (ruler.gd). The number pad and tools live in main.gd.

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/palette.gd")
const C = preload("res://scripts/clues.gd")
const M = preload("res://scripts/modes.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")
const Wood = preload("res://scripts/wood.gd")
const RIM := 5.0  # the table's edge, drawn outside the squares

signal cell_pressed(index: int)
signal move_requested(dr: int, dc: int)
signal swept(from: int, to: int)

var host = null
var _pop_cell := -1
var _pop_t := 1.0
var _press := -1
const ALL := -2  # shine(): the whole table
var _shine_cage := -1
var _shine_t := 1.0


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	accessibility_name = I18n.t("Killer Sudoku board")
	resized.connect(queue_redraw)


func cell_size() -> float:
	return size.x / 9.0


func cell_rect(i: int) -> Rect2:
	var s := cell_size()
	return Rect2((i % 9) * s, (i / 9) * s, s, s)


func cell_at(pos: Vector2) -> int:
	var s := cell_size()
	if s <= 0.0 or pos.x < 0.0 or pos.y < 0.0 or pos.x >= size.x or pos.y >= size.y:
		return -1
	return int(pos.y / s) * 9 + int(pos.x / s)


func pop(i: int) -> void:
	_pop_cell = i
	_pop_t = 0.0
	if host != null and host.motion.reduced_motion:
		_pop_t = 1.0
	set_process(_pop_t < 1.0 or _shine_t < 1.0)
	queue_redraw()


## A light runs once over a cage that was just finished, or over the whole table (ALL).
func shine(k: int) -> void:
	_shine_cage = k
	_shine_t = 0.0
	set_process(true)


func _process(delta: float) -> void:
	_shine_t = minf(1.0, _shine_t + delta / (1.1 if _shine_cage == ALL else 0.6))
	_pop_t = minf(1.0, _pop_t + delta / 0.18)
	queue_redraw()
	if _pop_t >= 1.0 and _shine_t >= 1.0:
		set_process(false)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var i := cell_at(e.position)
		if i >= 0:
			grab_focus()
			_press = i
			cell_pressed.emit(i)
			accept_event()
	elif e is InputEventMouseButton and not e.pressed:
		_press = -1
	elif e is InputEventMouseMotion and _press >= 0 and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		var j := cell_at(e.position)
		if j >= 0 and maxi(absi(R.row(j) - R.row(_press)), absi(R.col(j) - R.col(_press))) >= 2:
			swept.emit(_press, j)
			accept_event()
	elif e is InputEventKey and e.pressed and not e.echo:
		var d := {KEY_LEFT: Vector2i(0, -1), KEY_RIGHT: Vector2i(0, 1), KEY_UP: Vector2i(-1, 0), KEY_DOWN: Vector2i(1, 0)}
		if d.has(e.keycode):
			move_requested.emit(d[e.keycode].x, d[e.keycode].y)
			accept_event()


func _ink() -> Color:
	return Color("#000000") if Display.high_contrast else P.INK


func _draw() -> void:
	if host == null or host.p.is_empty():
		return
	var s := cell_size()
	var sel: int = host.sel
	var vals: Array = host.vals
	var hint: Dictionary = host.hint
	var marks: Array = hint.get("marks", [])
	var target: int = hint.get("cell", -1) if not hint.has("drop") else -1
	var wrong: Array = host.wrong_cells()
	var ink := _ink()
	draw_rect(Rect2(Vector2.ZERO, size).grow(RIM), ink if Display.high_contrast else P.FRAME)
	var sel_digit := int(vals[sel]) if sel >= 0 else 0
	for i in 81:
		var rc := cell_rect(i)
		_draw_wood(i, rc, s)
		if i in wrong:
			draw_rect(rc, P.RED_TINT)
		elif i == sel or i == target:
			draw_rect(rc, P.HILITE)
		elif i in marks:
			draw_rect(rc, Color(P.HILITE_SOFT, 0.86))
		elif sel >= 0 and (R.row(i) == R.row(sel) or R.col(i) == R.col(sel) or R.box(i) == R.box(sel)):
			draw_rect(rc, Color(1, 1, 1, 0.42))
	if _shine_t < 1.0:
		for i in 81:
			if _shine_cage == ALL or (not host.cuts.is_empty() and int(host.p["cage"][i]) == _shine_cage):
				var at := (R.col(i) + R.row(i)) / 16.0
				draw_rect(cell_rect(i), Color(1, 1, 1, 0.75 * maxf(0.0, 1.0 - absf(_shine_t * 1.6 - 0.3 - at) * 4.0)))
	_draw_seams(s, ink)
	for i in 81:
		_draw_cell(i, s, vals, sel_digit, wrong)
	if host.p.has("links"):
		_draw_dots(s)
	if hint.has("drop"):
		_draw_crossed(hint["drop"], s)
	_draw_ruler(s)
	if target >= 0:
		var tr := cell_rect(target).grow(-1.0)
		draw_rect(tr, P.PEN_DEEP if not Display.high_contrast else ink, false, 4.0)
		draw_rect(tr.grow(-5.0), P.PEN if not Display.high_contrast else ink, false, 1.5)
	if sel >= 0:
		draw_rect(cell_rect(sel).grow(-0.5), P.PEN_DEEP if not Display.high_contrast else ink, false, 4.0)


## The piece of wood under square `i`. A cage keeps one sheet of veneer, so its grain runs on
## from square to square. Dots boards have no cages: there each box is one piece.
func _draw_wood(i: int, rc: Rect2, s: float) -> void:
	var k: int = R.box(i) if host.cuts.is_empty() else int(host.p["cage"][i])
	var cut: Dictionary = {"wood": 0 if R.box(i) % 2 == 0 else 2, "across": R.box(i) % 2 == 1, "from": Vector2i(k % 8, k * 3 % 8)} if host.cuts.is_empty() else host.cuts[k]
	if Display.high_contrast:
		draw_rect(rc, [Color.WHITE, Color("#E6E6E6"), Color("#F4F4F4"), Color("#DADADA"), Color("#EDEDED")][cut["wood"]])
		return
	var at := Vector2i(R.col(i), R.row(i)) + (cut["from"] as Vector2i)
	if cut["across"]:
		at = Vector2i(at.y, at.x)
	var src := Rect2(Vector2(at.x % Wood.TILE, at.y % Wood.TILE) * Wood.TEXELS, Vector2(Wood.TEXELS, Wood.TEXELS))
	draw_texture_rect_region(Wood.sheets()[cut["wood"]], rc, src, Color.WHITE, cut["across"])
	if host.is_given(i):
		draw_rect(rc, Color(P.FRAME, 0.16))
	if not host.cuts.is_empty() and host.oiled.has(k):
		# A finished cage is polished: a soft band of light crosses the piece.
		var d := (R.col(i) + R.row(i)) % 3
		draw_colored_polygon(PackedVector2Array([rc.position + Vector2(s * (0.15 + 0.2 * d), 0), rc.position + Vector2(s * (0.55 + 0.2 * d), 0),
			rc.position + Vector2(s * (0.2 + 0.2 * d), s), rc.position + Vector2(maxf(0.0, s * (0.2 * d - 0.2)), s)]), Color(1, 1, 1, 0.34))


## Hairlines inside a piece, dark seams between pieces (brass round a finished one), and brass
## strips between the boxes.
func _draw_seams(s: float, ink: Color) -> void:
	var hc: bool = Display.high_contrast
	var hair := Color(ink, 0.45 if hc else 0.24)
	var cage: Array = host.p["cage"]
	var whole: bool = not host.cuts.is_empty()
	for pass_no in 2:
		for i in 81:
			for right in [true, false]:
				if (right and i % 9 == 8) or (not right and i >= 72):
					continue
				var n: int = i + (1 if right else 9)
				var cutline: bool = whole and int(cage[i]) != int(cage[n])
				if cutline != (pass_no == 1):
					continue
				var rc := cell_rect(i)
				var a := rc.position + (Vector2(s, 0) if right else Vector2(0, s))
				var b := rc.end
				if not cutline:
					draw_line(a, b, hair, 1.0)
					continue
				var brass: bool = not hc and (host.oiled.has(int(cage[i])) or host.oiled.has(int(cage[n])))
				var along := (b - a).normalized()
				draw_line(a - along, b + along, ink if hc else P.SEAM, 3.4 if brass else 2.4)
				if brass:
					draw_line(a, b, P.BRASS, 1.4)
	for k in [3, 6]:
		for ends in [[Vector2(k * s, 0), Vector2(k * s, size.y)], [Vector2(0, k * s), Vector2(size.x, k * s)]]:
			draw_line(ends[0], ends[1], ink if hc else P.SEAM, 5.0)
			if not hc:
				draw_line(ends[0], ends[1], P.BRASS, 2.2)


## Numbers a hint wants crossed out: red, struck through, in the place a note would have.
func _draw_crossed(drop: Dictionary, s: float) -> void:
	var red := P.RED if not Display.high_contrast else Color("#7A0C07")
	for c in drop:
		var rc := cell_rect(c)
		draw_rect(rc.grow(-1.5), P.CELL)
		draw_rect(rc.grow(-1.5), red, false, 2.0)
		_draw_notes(rc, drop[c], host.is_anchor(c), red, true)
		if host.is_anchor(c):
			_draw_sum(c, rc, s)


## The ruler: what lies outside the measured row, column or box dims; the squares the sum is for
## get a heavy double frame.
func _draw_ruler(s: float) -> void:
	var m: Dictionary = host.measure
	if m.is_empty():
		return
	for i in 81:
		if not i in m["cells"] and not i in m["lit"]:
			draw_rect(cell_rect(i), Color(P.PEN_DEEP, 0.50))
	for i in m["lit"]:
		draw_rect(cell_rect(i).grow(-2.0), P.PEN_DEEP, false, 4.0)
		draw_rect(cell_rect(i).grow(-5.5), P.CELL, false, 2.0)


func _draw_cell(i: int, s: float, vals: Array, sel_digit: int, wrong: Array) -> void:
	var rc := cell_rect(i)
	var d := int(vals[i])
	var anchor: bool = host.is_anchor(i)
	if d > 0:
		# Under a total the number is a little smaller and sits low, so the two never touch.
		var size_px := int(s * (0.50 if anchor else 0.64))
		var col: Color = P.RED if i in wrong else (P.INK if host.is_given(i) else P.PEN)
		if Display.high_contrast:
			col = Color("#000000") if i not in wrong else Color("#7A0C07")
		var pos := rc.position + Vector2(s * (0.60 if anchor else 0.5), s * (0.93 if anchor else 0.73))
		var scale_pop := 1.0
		if i == _pop_cell and _pop_t < 1.0:
			scale_pop = 1.0 + 0.28 * sin(_pop_t * PI)
		var px := int(size_px * scale_pop)
		var w: float = host.f_num.get_string_size(str(d), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(host.f_num, Vector2(pos.x - w / 2.0, pos.y), str(d), HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
		if sel_digit > 0 and d == sel_digit and i != host.sel:
			draw_arc(Vector2(pos.x, pos.y - size_px * 0.35), s * (0.27 if anchor else 0.36), 0.0, TAU, 28, _ink(), 2.0, true)
		if i in wrong:
			draw_line(rc.position + Vector2(s * 0.14, s * 0.86), rc.position + Vector2(s * 0.86, s * 0.14), col, 2.6)
	else:
		var m: int = host.notes[i]
		if m != 0:
			_draw_notes(rc, m, anchor, P.PEN_DEEP if not Display.high_contrast else Color("#000000"))
	if host.is_given(i):
		# A folded corner marks a starting number whatever is highlighted, also in High contrast.
		var at := rc.position + Vector2(2.0, 2.0)
		draw_colored_polygon(PackedVector2Array([at, at + Vector2(s * 0.2, 0), at + Vector2(0, s * 0.2)]), _ink())
	if anchor:
		_draw_sum(i, rc, s)


func _draw_notes(rc: Rect2, mask: int, anchor: bool, col: Color, struck: bool = false) -> void:
	var s := rc.size.x
	var f: Font = host.f_ui_bold
	for dgt in range(1, 10):
		if not (mask & (1 << (dgt - 1))):
			continue
		var at := Vector2.ZERO
		var px := int(s * 0.31)
		if anchor:
			# Under the total: 1 to 5 on one row, 6 to 9 on the next.
			var upper := dgt <= 5
			var idx := (dgt - 1) if upper else (dgt - 6)
			at = Vector2(s * (0.5 + (idx - (2.0 if upper else 1.5)) * 0.19), s * (0.57 if upper else 0.83))
			px = int(s * 0.29)
		else:
			# Dots sit mid-border, so the notes nearest them (2, 4, 6, 8) move in.
			var g := 0.24 if host.p.has("links") and dgt % 2 == 0 else 0.29
			at = Vector2(s * (0.5 + ((dgt - 1) % 3 - 1) * g), s * (0.5 + ((dgt - 1) / 3 - 1) * g))
		at += rc.position
		var w := f.get_string_size(str(dgt), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(f, Vector2(at.x - w / 2.0, at.y + px * 0.36), str(dgt), HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
		if struck:
			draw_line(at + Vector2(-w * 0.55, px * 0.42), at + Vector2(w * 0.55, -px * 0.42), Color(col, 0.75), 1.2, true)


func _draw_sum(i: int, rc: Rect2, s: float) -> void:
	var total := M.corner(host.p, i)
	var px: int = 18 if Display.large_text else 16
	var f: Font = host.f_ui_bold
	# A long corner such as 378× shrinks to stay inside its own square.
	while px > 12 and f.get_string_size(total, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > s - 5.0:
		px -= 1
	draw_string(f, rc.position + Vector2(3.5, 2.0 + px * 0.78), total, HORIZONTAL_ALIGNMENT_LEFT, -1, px, _ink())


## White dots are open circles and black dots are filled, so they differ without color.
func _draw_dots(s: float) -> void:
	var radius := maxf(5.0, s * 0.135)
	var ink := _ink()
	for i in 81:
		for link in host.p["links"][i]:
			if link[0] < i or link[1] == C.GAP:
				continue
			var at := (cell_rect(i).get_center() + cell_rect(link[0]).get_center()) / 2.0
			draw_circle(at, radius + 1.5, P.CELL, true, -1.0, true)
			if link[1] == C.BLACK:
				draw_circle(at, radius, ink, true, -1.0, true)
			else:
				draw_arc(at, radius - 1.0, 0.0, TAU, 24, ink, 2.0, true)
