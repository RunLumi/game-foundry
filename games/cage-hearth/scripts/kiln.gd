extends Control
## The board: cages are slabs of dry clay in dark grout. A cage that meets its clue is fired: it
## glows, then stands there glazed, with a relief of its own. Squares are transparent buttons, so
## focus, keyboard and screen readers work; everything visible is drawn here.

signal chosen(cell: int)

const P = preload("res://scripts/palette.gd")
const Glaze = preload("res://scripts/glaze.gd")
const Rules = preload("res://scripts/rules.gd")
const FIRE_S := 0.55
const SHINE_S := 1.1
const LEAST_PX := 16  # for clues and notes; they grow with the squares

var level: Dictionary = {}
var entries: Array = []
var notes: Array = []
var squares: Array[Button] = []
var selected := -1
var hint_cells: Array = []
var hint_area: Array = []
var solved := false
var still := false   # no motion
var small := false   # a picture in the "?" sheet
var font: Font

var _heat: Array = []   # per cage: 0 dry clay, 1 glazed
var _glaze: Array = []
var _cage_of: Array = []
var _bad := {}
var _shine := 1.0
var _fire: Tween


func _init() -> void:
	resized.connect(_place)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func open(new_level: Dictionary, new_entries: Array, new_notes: Array) -> void:
	level = new_level
	selected = -1
	hint_cells = []
	hint_area = []
	_shine = 1.0
	if _fire != null:
		_fire.kill()
	var n: int = level["size"]
	_cage_of = Rules.blank(level)
	for i in level["cages"].size():
		for cell in level["cages"][i]["cells"]:
			_cage_of[int(cell)] = i
	_choose_glazes(n)
	while squares.size() > n * n:
		var last: Button = squares.pop_back()
		remove_child(last)
		last.queue_free()
	while squares.size() < n * n:
		squares.append(_square(squares.size()))
	entries = new_entries
	notes = new_notes
	_find_faults()
	_heat = range(level["cages"].size()).map(func(i: int) -> float: return 1.0 if is_fired(i) else 0.0)
	_place()


func _square(index: int) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_ALL
	b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	for item in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(item, StyleBoxEmpty.new())
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = P.EMBER
	ring.set_border_width_all(3)
	ring.set_corner_radius_all(6)
	b.add_theme_stylebox_override("focus", ring)
	b.pressed.connect(func() -> void: chosen.emit(index))
	add_child(b)
	return b


## Six glazes so that cages side by side differ; the first free one, starting at a place of its own.
func _choose_glazes(n: int) -> void:
	_glaze = []
	for i in level["cages"].size():
		var near := {}
		for cell in level["cages"][i]["cells"]:
			for other in _around(int(cell), n):
				if other >= 0 and _cage_of[other] < i:
					near[_glaze[_cage_of[other]]] = true
		var pick: int = (i * 5 + int(level["cages"][i]["target"])) % 6
		for k in 6:
			if not near.has((pick + k) % 6):
				pick = (pick + k) % 6
				break
		_glaze.append(pick)


## The squares above, right, below and left; -1 past the edge.
static func _around(cell: int, n: int) -> Array:
	return [cell - n if cell >= n else -1, cell + 1 if cell % n < n - 1 else -1,
		cell + n if cell < n * (n - 1) else -1, cell - 1 if cell % n > 0 else -1]


func side() -> float:
	return minf(size.x, size.y)


func unit() -> float:
	return (side() - 8.0) / float(level["size"])


func _origin() -> Vector2:
	return (size - Vector2(side(), side())) * 0.5 + Vector2(4, 4)


func rect_of(cell: int) -> Rect2:
	var n: int = level["size"]
	return Rect2(_origin() + Vector2(cell % n, cell / n) * unit(), Vector2(unit(), unit()))


func _place() -> void:
	if level.is_empty():
		return
	for i in squares.size():
		var r := rect_of(i)
		squares[i].position = r.position
		squares[i].size = r.size
	queue_redraw()


# ── what the board shows ────────────────────────────────────────────────────
## Shows a changed board; cages that now meet their clue are fired. Returns how many are new.
func show_entries(new_entries: Array, new_notes: Array) -> int:
	entries = new_entries
	notes = new_notes
	_find_faults()
	var lit: Array = []
	for i in _heat.size():
		if not is_fired(i):
			_heat[i] = 0.0
		elif _heat[i] == 0.0:
			lit.append(i)
			_heat[i] = 1.0 if still else 0.01
	if not lit.is_empty() and not still and is_inside_tree():
		_burn(lit)
	queue_redraw()
	return lit.size()


func _burn(lit: Array) -> void:
	if _fire != null and _fire.is_running():
		_fire.kill()
		for i in _heat.size():
			if _heat[i] > 0.0 and not lit.has(i):
				_heat[i] = 1.0
	_fire = create_tween()
	_fire.tween_method(func(t: float) -> void:
		for i in lit:
			_heat[i] = maxf(0.01, t) if is_fired(i) else 0.0  # a number may be taken out while it burns
		queue_redraw(), 0.0, 1.0, FIRE_S)
	if solved:
		_shine = 0.0
		_fire.tween_method(func(t: float) -> void:
			_shine = t
			queue_redraw(), 0.0, 1.0, SHINE_S)


func is_fired(cage: int) -> bool:
	var c: Dictionary = level["cages"][cage]
	return Rules.cage_done(c, entries) and not c["cells"].any(func(cell: int) -> bool: return _bad.has(cell))


func _find_faults() -> void:
	_bad = {}
	for fault in Rules.problems(level, entries):
		for cell in fault["cells"]:
			_bad[int(cell)] = true


func has_faults() -> bool:
	return not _bad.is_empty()


func is_faulty(cell: int) -> bool:
	return _bad.has(cell) and int(entries[cell]) > 0


func cage_at(cell: int) -> int:
	return _cage_of[cell]


func moving() -> bool:
	return _fire != null and _fire.is_running()


# ── drawing ─────────────────────────────────────────────────────────────────
func _draw() -> void:
	if level.is_empty():
		return
	var n: int = level["size"]
	var u := unit()
	var frame := StyleBoxFlat.new()
	frame.bg_color = P.GROUT
	frame.set_corner_radius_all(10)
	draw_style_box(frame, Rect2(_origin() - Vector2(4, 4), Vector2(side(), side())))
	var near: int = _cage_of[selected] if selected >= 0 else -1
	for cell in n * n:
		var cage: int = _cage_of[cell]
		var r := rect_of(cell)
		var open := _around(cell, n).map(func(o: int) -> bool: return o >= 0 and _cage_of[o] == cage)
		var heat: float = _heat[cage]
		var fill: Color = P.CLAY[cage % 2]
		if heat > 0.0:
			var glaze: Color = P.GLAZES[_glaze[cage]]
			fill = fill.lerp(P.HEAT, minf(1.0, heat * 3.0)) if heat < 0.34 else P.HEAT.lerp(glaze, (heat - 0.34) / 0.66)
		if cage == near and heat == 0.0:
			fill = fill.lerp(P.CHOSEN, 0.55)
		Glaze.tile(self, r, open, fill, 2.5, u * 0.16)
		if heat == 0.0:
			Glaze.grain(self, r.grow(-4.0), cell + cage * 7)
		_seams(r, open, u)
		for turn in [[0, 1, 1 - n], [0, 3, -1 - n], [2, 1, 1 + n], [2, 3, n - 1]]:
			if open[turn[0]] and open[turn[1]] and _cage_of[cell + turn[2]] != cage:
				Glaze.inner_corner(self, r, turn[1] == 1, turn[0] == 2, 2.5)
		if heat >= 1.0:
			Glaze.relief(self, r.get_center() + Vector2(0, u * 0.06), u * 0.36, _glaze[cage], Color(P.GROUT, 0.22))
			if not open[0] and not open[3]:
				Glaze.gloss(self, r.grow(-3.0), 1.0)
	if solved and _shine < 1.0:
		_sweep(n, u)
	for cell in hint_area:
		_wash(int(cell), u)
	if selected >= 0 and not solved:
		var r := rect_of(selected).grow(-3.5)
		draw_rect(r, P.CHOSEN)
		draw_rect(r, P.INK, false, 3.0)
	for i in level["cages"].size():
		_clue(level["cages"][i])
	for cell in n * n:
		_number(cell, u)
	for cell in hint_cells:
		_ring(rect_of(int(cell)), u)


## Thin lines between the squares of one cage.
func _seams(r: Rect2, open: Array, u: float) -> void:
	if open[1]:
		draw_line(Vector2(r.end.x, r.position.y + u * 0.14), Vector2(r.end.x, r.end.y - u * 0.14), Color(P.GROUT, 0.35), 1.0)
	if open[2]:
		draw_line(Vector2(r.position.x + u * 0.14, r.end.y), Vector2(r.end.x - u * 0.14, r.end.y), Color(P.GROUT, 0.35), 1.0)


func _sweep(n: int, u: float) -> void:
	for cell in n * n:
		var at := float(cell / n + cell % n) / (2.0 * n)
		var glow := 1.0 - absf(_shine * 1.4 - 0.2 - at) * 5.0
		if glow > 0.0:
			draw_rect(rect_of(cell).grow(-3.0), Color(1, 1, 1, glow * 0.55))


## The squares a hint speaks of.
func _wash(cell: int, u: float) -> void:
	var r := rect_of(cell).grow(-4.0)
	draw_rect(r, Color(P.CHOSEN, 0.6))
	draw_rect(r, P.EMBER, false, 1.5)


func _ring(r: Rect2, u: float) -> void:
	draw_rect(r.grow(-2.0), P.EMBER, false, 4.0)


func _clue(cage: Dictionary) -> void:
	var first: int = cage["cells"].min()
	var r := rect_of(first)
	var px := 13 if small else clampi(int(r.size.x * 0.27), LEAST_PX, 26)
	_write(r.position + Vector2(maxf(5.0, r.size.x * 0.09), 2 + r.size.x * 0.02 + font.get_ascent(px) * 0.86), Rules.label(cage), px, P.INK)


## Always from left to right: 30× is 30× in Arabic too.
func _write(at: Vector2, text: String, px: int, ink: Color) -> void:
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink, TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_LTR)


func _number(cell: int, u: float) -> void:
	var r := rect_of(cell)
	var value := int(entries[cell])
	if value > 0:
		var px := 18 if small else clampi(int(u * 0.56), 20, 56)
		var wide := font.get_string_size(str(value), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var at := Vector2(r.get_center().x - wide * 0.5 + (u * 0.16 if small else 0.0), r.end.y - u * 0.13 - font.get_descent(px) * 0.35)
		var bad := _bad.has(cell)
		_write(at, str(value), px, P.WARN if bad else P.INK)
		if bad:
			draw_line(Vector2(r.position.x + u * 0.2, r.end.y - u * 0.09), Vector2(r.end.x - u * 0.2, r.end.y - u * 0.09), P.WARN, 3.0)
			draw_line(Vector2(r.end.x - u * 0.28, r.position.y + u * 0.14), Vector2(r.end.x - u * 0.12, r.position.y + u * 0.3), P.WARN, 3.0, true)
			draw_line(Vector2(r.end.x - u * 0.12, r.position.y + u * 0.14), Vector2(r.end.x - u * 0.28, r.position.y + u * 0.3), P.WARN, 3.0, true)
		return
	var mask := int(notes[cell]) if notes.size() > cell else 0
	if mask == 0:
		return
	var marks: Array = range(1, 8).filter(func(d: int) -> bool: return bool(mask & (1 << (d - 1))))
	var note := clampi(int(u * 0.24), LEAST_PX, 24)
	var step := minf((u - 9.0) * 0.25, note * 0.9)
	var rows: Array = [marks] if marks.size() <= 4 else [marks.slice(0, 4), marks.slice(4)]
	for i in rows.size():
		for k in rows[i].size():
			_write(Vector2(r.position.x + 5.0 + step * k, r.end.y - 6.0 - note * 0.88 * (rows.size() - 1 - i)), str(rows[i][k]), note, P.MUTED)
