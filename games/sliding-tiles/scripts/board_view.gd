extends Control
## The tray with its tiles. All tiles are cut from one plank or one picture, so the grain runs on
## from tile to tile when they are in order: two neighbors that are both home close the groove
## between them, and a brass pin sits in every tile that is home. A tile in line with the gap is
## tapped or pulled, and everything between moves with it. Each cell also has a transparent button,
## for the keyboard and for screen readers.

signal pushed(cell: int, how_far: float)
signal refused(cell: int)

const P = preload("res://scripts/palette.gd")
const Rules = preload("res://scripts/rules.gd")
const Display = preload("res://scripts/display.gd")
const SLIDE_S := 0.13
const FILL_S := 0.42
const SWEEP_S := 0.9
const PULL_PX := 7.0      # a finger that moves less has tapped
const LET_GO := 0.33      # pulled further than this share of a cell, the tiles go on by themselves
const FRAME := 0.052      # the walnut frame, as a share of the tray

var n := 3
var entries: Array = []
var goal: Array = []
var face := "numbers"
var plank: Texture2D
var picture: Texture2D
var font: Font
var still := false        # no motion
var small := false        # a drawing in a sheet: no buttons, no touch
var solved := false
var hint_tiles: Array = []   # values of the tiles the hint is about
var hint_cells: Array = []   # where they belong
var hint_push := -1          # the cell to push next
var places: Array[Button] = []

var _home: Dictionary = {}   # value -> its cell in the finished board
var _shift: Dictionary = {}  # value -> how far its tile still is from its cell, in cells
var _slide: Tween
var _shine: Tween
var _fill := 0.0             # the last piece: 0 above the tray, 1 in it
var _sweep := 1.0
var _grab := -1
var _grab_at := Vector2.ZERO
var _pulled := false
var _bump: Tween


func _init() -> void:
	resized.connect(_place)
	mouse_filter = Control.MOUSE_FILTER_STOP


func open(new_n: int, new_entries: Array, new_goal: Array) -> void:
	_stop()
	n = new_n
	entries = new_entries
	goal = new_goal
	_home = {}
	for cell in goal.size():
		_home[int(goal[cell])] = cell
	solved = Rules.complete(entries, goal)
	_fill = 1.0 if solved else 0.0
	hint_tiles = []
	hint_cells = []
	hint_push = -1
	if small:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		_make_places()
	_place()


func _make_places() -> void:
	while places.size() > n * n:
		var last: Button = places.pop_back()
		remove_child(last)
		last.queue_free()
	while places.size() < n * n:
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ring := StyleBoxFlat.new()
		ring.bg_color = P.CLEAR
		ring.border_color = P.RING
		ring.set_border_width_all(4)
		ring.set_corner_radius_all(10)
		ring.shadow_color = P.RING_EDGE
		ring.shadow_size = 2
		b.add_theme_stylebox_override("focus", ring)
		b.pressed.connect(_pressed.bind(places.size()))
		b.name = "Cell%d" % places.size()
		add_child(b)
		places.append(b)


func _pressed(cell: int) -> void:
	if Rules.line(n, entries, cell).is_empty():
		refused.emit(cell)
	else:
		pushed.emit(cell, 0.0)


func _stop() -> void:
	for tween in [_slide, _shine, _bump]:
		if tween != null:
			tween.kill()
	_shift = {}
	_sweep = 1.0
	_grab = -1


# ── geometry ────────────────────────────────────────────────────────────────
func tray() -> Rect2:
	var side := floorf(minf(size.x, size.y))
	return Rect2(((size - Vector2(side, side)) * 0.5).floor(), Vector2(side, side))


func well() -> Rect2:
	var out := tray()
	return out.grow(-roundf(out.size.x * FRAME))


func pitch() -> float:
	return well().size.x / n


func cell_rect(cell: int) -> Rect2:
	var p := pitch()
	return Rect2(well().position + Vector2(cell % n, cell / n) * p, Vector2(p, p))


func _cell_at(at: Vector2) -> int:
	var inside := (at - well().position) / pitch()
	if inside.x < 0.0 or inside.y < 0.0 or inside.x >= n or inside.y >= n:
		return -1
	return int(inside.y) * n + int(inside.x)


func _place() -> void:
	for i in places.size():
		var rect := cell_rect(i).grow(-2.0)
		places[i].position = rect.position
		places[i].size = rect.size
	queue_redraw()


# ── touch ───────────────────────────────────────────────────────────────────
func _gui_input(event: InputEvent) -> void:
	if small or solved:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_grab = _cell_at(event.position)
			_grab_at = event.position
			_pulled = false
			if _grab >= 0:
				_finish_slide()
		elif _grab >= 0:
			if event.canceled:  # the system has taken the finger for a gesture of its own
				_settle()
			else:
				_drop(event.position)
			_grab = -1
		accept_event()
	elif event is InputEventMouseMotion and _grab >= 0:
		_pull(event.position)
		accept_event()


## How far the finger has pulled toward the gap, 0 to 1.
func _share(at: Vector2) -> float:
	var way := _way(_grab)
	return clampf((at - _grab_at).dot(way) / pitch(), 0.0, 1.0)


## The direction in which the tiles at `cell` can move.
func _way(cell: int) -> Vector2:
	var gap := entries.find(0)
	return Vector2(signi(gap % n - cell % n), 0) if gap / n == cell / n else Vector2(0, signi(gap / n - cell / n))


func _pull(at: Vector2) -> void:
	if at.distance_to(_grab_at) > PULL_PX:
		_pulled = true
	var moving := Rules.line(n, entries, _grab)
	if not _pulled or moving.is_empty():
		return
	var way := _way(_grab) * _share(at)
	for cell in moving:
		_shift[int(entries[cell])] = way
	queue_redraw()


func _drop(at: Vector2) -> void:
	var cell := _grab
	if Rules.line(n, entries, cell).is_empty():
		if not _pulled or at.distance_to(_grab_at) > PULL_PX:
			refused.emit(cell)
		return
	var share := _share(at) if _pulled else 0.0
	if not _pulled or share > LET_GO:
		_shift = {}
		pushed.emit(cell, share)
	else:
		_settle()


# ── motion ──────────────────────────────────────────────────────────────────
## Shows new entries; the tiles that moved slide from where they were, or go on from where the
## finger has left them.
func show_entries(next: Array, how_far: float = 0.0) -> void:
	_finish_slide()
	var before := entries
	entries = next
	_shift = {}
	for cell in n * n:
		var value := int(next[cell])
		if value != 0 and int(before[cell]) != value:
			var from := before.find(value)
			_shift[value] = Vector2(from % n - cell % n, from / n - cell / n) * (1.0 - how_far)
	solved = Rules.complete(entries, goal)
	_settle()
	if solved:
		_finish_board()
	else:
		_fill = 0.0


func _settle() -> void:
	if still or not is_inside_tree() or _shift.is_empty():
		_shift = {}
		queue_redraw()
		return
	var from := _shift.duplicate()
	_slide = create_tween()
	_slide.tween_method(_slide_to.bind(from), 1.0, 0.0, SLIDE_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_slide.tween_callback(func() -> void:
		_shift = {}
		queue_redraw())


func _slide_to(left: float, from: Dictionary) -> void:
	for value in from:
		_shift[value] = from[value] * left
	queue_redraw()


func _finish_slide() -> void:
	if _slide != null:
		_slide.kill()
	_shift = {}
	queue_redraw()


## The last piece drops in, then light runs over the whole plank once.
func _finish_board() -> void:
	if _shine != null:
		_shine.kill()
	if still or not is_inside_tree():
		_fill = 1.0
		_sweep = 1.0
		queue_redraw()
		return
	_fill = 0.0
	_sweep = 0.0
	_shine = create_tween()
	_shine.tween_interval(SLIDE_S)
	_shine.tween_method(func(v: float) -> void:
		_fill = v
		queue_redraw(), 0.0, 1.0, FILL_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_shine.tween_method(func(v: float) -> void:
		_sweep = v
		queue_redraw(), 0.0, 1.0, SWEEP_S)


## A tile that cannot move leans a little toward the finger and back.
func bump(cell: int) -> void:
	if still or not is_inside_tree() or cell < 0 or int(entries[cell]) == 0:
		return
	_finish_slide()
	var value := int(entries[cell])
	if _bump != null:
		_bump.kill()
	_bump = create_tween()
	for x in [0.05, -0.04, 0.02, 0.0]:
		_bump.tween_method(func(v: float) -> void:
			if v == 0.0:
				_shift.erase(value)
			else:
				_shift[value] = Vector2(v, 0)
			queue_redraw(), _shift.get(value, Vector2.ZERO).x, x, 0.045)


# ── drawing ─────────────────────────────────────────────────────────────────
func _draw() -> void:
	if entries.is_empty() or size.x < 20.0:
		return
	_draw_tray()
	var tiles: Array = range(n * n).filter(func(c: int) -> bool: return int(entries[c]) != 0)
	if _fill >= 1.0:
		_draw_whole()
	else:
		for cell in tiles:
			_draw_shadow(cell)
		for cell in tiles:
			_draw_tile(cell)
		if solved and _fill > 0.0:
			_draw_last()
	if not solved:
		_draw_hint()
	if _sweep < 1.0 and _sweep > 0.0:
		_draw_sweep()


func _draw_tray() -> void:
	var out := tray()
	var inner := well()
	var edge := out.position.x - inner.position.x
	var box := StyleBoxFlat.new()
	box.bg_color = P.WALNUT
	box.set_corner_radius_all(roundi(-edge * 0.9))
	box.border_color = P.WALNUT_LIGHT
	box.border_width_top = 2
	box.border_width_left = 1
	if not small:
		box.shadow_color = Color(P.INK, 0.34)
		box.shadow_size = roundi(-edge * 0.7)
		box.shadow_offset = Vector2(0, -edge * 0.55)
	draw_style_box(box, out)
	# Mitred corners, as in a picture frame.
	for corner in 4:
		var a := Vector2(out.position.x if corner % 2 == 0 else out.end.x, out.position.y if corner < 2 else out.end.y)
		var b := Vector2(inner.position.x if corner % 2 == 0 else inner.end.x, inner.position.y if corner < 2 else inner.end.y)
		draw_line(a.lerp(b, 0.25), b, Color(P.WALNUT_DARK, 0.75), 1.5, true)
	var floor_box := StyleBoxFlat.new()
	floor_box.bg_color = P.WELL
	floor_box.border_color = P.WALNUT_DARK
	floor_box.set_border_width_all(2)
	floor_box.set_corner_radius_all(roundi(pitch() * 0.07))
	draw_style_box(floor_box, inner.grow(2.0))


func _at(cell: int) -> Rect2:
	var rect := cell_rect(cell)
	rect.position += _shift.get(int(entries[cell]), Vector2.ZERO) * pitch()
	return rect


func is_home(cell: int) -> bool:
	return cell >= 0 and int(entries[cell]) != 0 and int(entries[cell]) == int(goal[cell]) \
		and not _shift.has(int(entries[cell]))


## Which sides of a tile have closed on their neighbor: [left, top, right, bottom].
func joined(cell: int) -> Array:
	if not is_home(cell):
		return [false, false, false, false]
	var x := cell % n
	var y := cell / n
	return [x > 0 and is_home(cell - 1), y > 0 and is_home(cell - n),
		x < n - 1 and is_home(cell + 1), y < n - 1 and is_home(cell + n)]


func _groove() -> float:
	return maxf(1.5, pitch() * 0.022)


func _draw_shadow(cell: int) -> void:
	var g := _groove()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0.55)
	box.set_corner_radius_all(roundi(pitch() * 0.09))
	draw_style_box(box, Rect2(_at(cell).position + Vector2(g, g * 2.4), Vector2.ONE * (pitch() - g * 2.0)))


## The outline of a tile inside its cell, in local pixels; a closed side reaches the edge of the cell.
func _outline(sides: Array) -> PackedVector2Array:
	var p := pitch()
	var g := _groove()
	var r := p * 0.085
	var left := 0.0 if sides[0] else g
	var top := 0.0 if sides[1] else g
	var right := p if sides[2] else p - g
	var bottom := p if sides[3] else p - g
	var out := PackedVector2Array()
	var corners := [[Vector2(left, top), Vector2(1, 1), sides[0] or sides[1], PI],
		[Vector2(right, top), Vector2(-1, 1), sides[1] or sides[2], PI * 1.5],
		[Vector2(right, bottom), Vector2(-1, -1), sides[2] or sides[3], 0.0],
		[Vector2(left, bottom), Vector2(1, -1), sides[3] or sides[0], PI * 0.5]]
	for c in corners:
		if c[2]:
			out.append(c[0])
			continue
		for step in 5:
			out.append(c[0] + c[1] * r + Vector2.from_angle(c[3] + PI * 0.125 * step) * r)
	return out


func _texture() -> Texture2D:
	return picture if face != "numbers" and picture != null else plank


func _draw_tile(cell: int) -> void:
	var value := int(entries[cell])
	var at := _at(cell).position
	var sides := joined(cell)
	_draw_wood(value, at, sides)
	_draw_mark(value, at, is_home(cell))


## The piece of plank or picture that belongs to this tile, with light on its upper edge.
func _draw_wood(value: int, at: Vector2, sides: Array, tint: Color = Color.WHITE) -> void:
	var p := pitch()
	var outline := _outline(sides)
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var belongs: int = _home[value]
	var origin := Vector2(belongs % n, belongs / n)
	for point in outline:
		points.append(at + point)
		uvs.append((origin + point / p) / n)
	var plain := Display.high_contrast and face == "numbers"
	if plain or _texture() == null:
		draw_colored_polygon(points, P.PLAIN if plain else P.MAPLE)
	else:
		draw_colored_polygon(points, tint, uvs, _texture())
	var g := _groove()
	var inset := p * 0.085
	for side in 4:
		if sides[side]:
			if side > 1:  # a closed groove is still a seam
				var a := at + (Vector2(p, 0) if side == 2 else Vector2(0, p))
				draw_line(a, at + Vector2(p, p), Color(P.TILE_INK, 0.28), 1.0)
			continue
		var bright: bool = side < 2
		var ink := Color(1, 1, 1, 0.5) if bright else Color(0.1, 0.03, 0.0, 0.42)
		var lo := g + (0.0 if sides[(side + 3) % 4 if side % 2 == 0 else 0] else inset)
		var near := g + 1.0
		var far := p - g - 1.0
		match side:
			0: draw_line(at + Vector2(near, lo), at + Vector2(near, p - lo), ink, 1.6, true)
			1: draw_line(at + Vector2(lo, near), at + Vector2(p - lo, near), ink, 1.8, true)
			2: draw_line(at + Vector2(far, lo), at + Vector2(far, p - lo), ink, 1.6, true)
			3: draw_line(at + Vector2(lo, far), at + Vector2(p - lo, far), ink, 2.2, true)


func _draw_mark(value: int, at: Vector2, home: bool) -> void:
	var p := pitch()
	if home:
		var pin := at + Vector2(p * 0.5, p * 0.885)
		var r := maxf(3.0, p * 0.042)
		draw_circle(pin, r + 1.5, P.BRASS_DARK, true, -1.0, true)
		draw_circle(pin, r, P.BRASS, true, -1.0, true)
	if face == "numbers":
		_draw_number(str(value), at + Vector2(p, p) * 0.5 - Vector2(0, p * 0.03), number_px())
	elif face == "both" or value in hint_tiles:
		var px := badge_px()
		var room := Vector2(maxf(px * 1.75, font.get_string_size(str(value), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + px * 0.7), px * 1.4)
		var plate := StyleBoxFlat.new()
		plate.bg_color = P.PLAIN
		plate.border_color = P.TILE_INK
		plate.set_border_width_all(1)
		plate.set_corner_radius_all(roundi(px * 0.35))
		var rect := Rect2(at + Vector2.ONE * (_groove() + p * 0.05), room)
		draw_style_box(plate, rect)
		_write(str(value), rect.get_center(), px, P.TILE_INK)


func number_px() -> int:
	return maxi(16, roundi(pitch() * (0.54 if Display.large_text else 0.47)))


func badge_px() -> int:
	return maxi(16, roundi(pitch() * (0.26 if Display.large_text else 0.21)))


## A number cut into the wood: light catches the lower edge of the cut.
func _draw_number(text: String, center: Vector2, px: int) -> void:
	if not Display.high_contrast:
		_write(text, center + Vector2(0, maxf(1.0, px * 0.04)), px, Color(P.CUT_LIGHT, 0.75))
	_write(text, center, px, Color.BLACK if Display.high_contrast else P.TILE_INK)


func _write(text: String, center: Vector2, px: int, ink: Color) -> void:
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	# Figures stand about 0.7 em tall on the line.
	draw_string(font, center + Vector2(-wide * 0.5, px * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


func _draw_last() -> void:
	var value := 0
	var cell := n * n - 1
	var at := cell_rect(cell).position - Vector2(0, pitch() * 0.28 * (1.0 - _fill))
	_draw_wood(value, at, [false, false, false, false], Color(1, 1, 1, clampf(_fill * 2.5, 0.0, 1.0)))


## The finished board is one piece of wood again.
func _draw_whole() -> void:
	var inner := well()
	var plain := Display.high_contrast and face == "numbers"
	if plain or _texture() == null:
		draw_rect(inner, P.PLAIN if plain else P.MAPLE)
	else:
		draw_texture_rect(_texture(), inner, false)
	draw_rect(inner, Color(1, 1, 1, 0.35), false, 1.5)
	if face == "numbers":
		for cell in n * n - 1:
			_draw_number(str(goal[cell]), cell_rect(cell).get_center() - Vector2(0, pitch() * 0.03), number_px())


func _draw_sweep() -> void:
	var inner := well()
	var wide := inner.size.x * 0.34
	var x := inner.position.x - wide * 2.0 + (inner.size.x + wide * 3.0) * _sweep
	var band := PackedVector2Array([Vector2(x + wide, inner.position.y), Vector2(x + wide * 2.0, inner.position.y),
		Vector2(x + wide, inner.end.y), Vector2(x, inner.end.y)])
	var frame := PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)])
	for piece in Geometry2D.intersect_polygons(band, frame):
		draw_colored_polygon(piece, Color(1.0, 0.95, 0.8, 0.34 * sin(_sweep * PI)))


## A double ring on the tiles the hint means, corners where they belong, an arrow on the push.
func _draw_hint() -> void:
	var p := pitch()
	for cell in hint_cells:
		_draw_corners(cell_rect(cell).grow(-p * 0.06))
	for cell in entries.size():
		if int(entries[cell]) in hint_tiles:
			var box := StyleBoxFlat.new()
			box.bg_color = P.CLEAR
			var plain := Display.high_contrast and face == "numbers"  # white would be lost on white
			box.border_color = P.RING_EDGE if plain else P.RING
			box.set_border_width_all(6 if plain else 4)
			box.set_corner_radius_all(roundi(p * 0.1))
			box.shadow_color = P.RING_EDGE
			box.shadow_size = 0 if plain else 3
			box.draw_center = false
			draw_style_box(box, _at(cell).grow(-_groove() - 1.0))
	if hint_push >= 0 and not Rules.line(n, entries, hint_push).is_empty():
		_draw_arrow()


func _draw_corners(rect: Rect2) -> void:
	var l := rect.size.x * 0.24
	for corner in 4:
		var at := Vector2(rect.position.x if corner % 2 == 0 else rect.end.x, rect.position.y if corner < 2 else rect.end.y)
		var dx := Vector2(l if corner % 2 == 0 else -l, 0)
		var dy := Vector2(0, l if corner < 2 else -l)
		for pen in [[P.RING_EDGE, 7.0], [P.BRASS, 3.5]]:
			draw_polyline(PackedVector2Array([at + dx, at, at + dy]), pen[0], pen[1], true)


func _draw_arrow() -> void:
	var way := _way(hint_push)
	var moving := Rules.line(n, entries, hint_push)
	var from := cell_rect(hint_push).get_center()
	var to := cell_rect(entries.find(0)).get_center() + way * pitch() * 0.1
	from += way * pitch() * (0.36 if moving.size() == 1 else 0.3)
	var side := Vector2(-way.y, way.x) * pitch() * 0.15
	var head := way * pitch() * 0.2
	var thick := clampf(pitch() * 0.075, 3.0, 6.0)
	for pen in [[P.RING_EDGE, thick + 5.0], [P.RING, thick]]:
		draw_line(from, to, pen[0], pen[1], true)
		draw_polyline(PackedVector2Array([to - head + side, to, to - head - side]), pen[0], pen[1], true)
		for end in [from, to, to - head + side, to - head - side]:
			draw_circle(end, pen[1] * 0.5, pen[0], true, -1.0, true)
