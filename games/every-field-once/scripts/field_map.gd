extends Control
## The parish from the air: fields with their crops, the hedges between them, a faint post at the middle of every
## square, milestones, and the lane the player lays. There are no grid lines. A finger drags the lane from
## square to square (the nearest square counts, so no drag needs to be exact); a tap on a laid stretch lifts it;
## a tap on a square chooses it, and then a square beside it, for players who do not drag. Every square is
## also a button without a face, for keys and screen readers. main.gd decides what a move does.

signal stretch_asked(a: int, c: int)
signal square_chosen(c: int)
signal placed  # the land has a new size or place on the screen

const Display = preload("res://scripts/kit/display.gd")
const Parish = preload("res://scripts/parish.gd")
const Rules = preload("res://scripts/rules.gd")

const EDGE := 0.5  # the least room left free round the land and its outer hedge
const MARGIN := 8.0  # the room it gets when the squares stay large enough without it
const LEAST_CELL := 52.0  # 44 points on a phone 320 points wide
const RIM := 0.09  # how far the outer hedge stands out, in squares
const MOST_CELL := 92.0
const GROW := 0.12  # seconds a new stretch takes to draw itself
const CART := 1.2  # seconds the cart takes round the road
const HEDGE_WIDE := 0.13  # of a square
## The lane's layers, widest first: [colour, width in squares]. With High contrast the lane is the heaviest
## thing on the map: a broad band in the ink of the look, with a clear rim and a fine line along its middle.
const LANE := [["lane_edge", 0.30], ["lane", 0.20]]
const LANE_HIGH := [["plain", 0.40], ["ink", 0.30], ["plain", 0.05]]
const TAP_MIDDLE := 0.25  # a tap this near the middle of a square chooses the square
const SIDES: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

var pal: Dictionary = {}
var font: Font
var board: Rules = null
var crops := PackedInt32Array()
var road: Array = []
var trouble: Array = []  # [{"kind", "squares"}], see main.gd
var pointing := -1  # the stretch the hint names
var subject_kind := ""  # "square" or "field": where the hint's reason looks
var subject := -1
var selected := -1
var coach := -1  # the stretch the first lesson shows
var locked := false  # the road is finished
var still := true  # nothing moves (reduced motion, tests, captures)
var show_focus := false
var plain := false  # a drawing on the help page: no buttons, deaf to the finger
var edge := EDGE
var most_cell := MOST_CELL
var posts := true
var layers := 3  # 1: the land, 2: the road and the marks (art/pictures.gd paints them apart)
var outline_field := -1  # a field the help page points out
var cell := 0.0
var origin := Vector2.ZERO
var buttons: Array[Button] = []
var bright := PackedFloat32Array()  # per field, 1 when the sun is on it
var _deg := PackedInt32Array()
var _grow := {}  # stretch -> [square it grows from, seconds so far]
var _cart := -1.0  # seconds the cart has been driving, -1 when it stands
var _ring := PackedInt32Array()  # the squares of the finished road, in order
var _pulse := 0.0
var _clock := 0.0
var _down := -1
var _at := -1
var _moved := false
var _press := Vector2.ZERO
var _box := StyleBoxFlat.new()
var _empty := StyleBoxEmpty.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE if plain else Control.MOUSE_FILTER_STOP
	resized.connect(_place)
	set_process(false)
	_place()


func open(b, crop_list: PackedInt32Array, r: Array) -> void:
	board = b
	crops = crop_list
	road = r
	for old in buttons:
		remove_child(old)
		old.queue_free()
	buttons.clear()
	for c in (0 if plain else b.w * b.h):
		var btn := Button.new()
		btn.flat = true
		btn.focus_mode = Control.FOCUS_ALL
		btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			btn.add_theme_stylebox_override(st, _empty)
		btn.pressed.connect(func() -> void: square_chosen.emit(c))
		btn.focus_entered.connect(queue_redraw)
		btn.focus_exited.connect(queue_redraw)
		add_child(btn)
		buttons.append(btn)
	bright.resize(b.number.size())
	bright.fill(0.0)
	_grow.clear()
	_cart = -1.0
	_pulse = 0.0
	_down = -1
	_place()


## Sizes the land to the room there is and puts the squares' buttons on it.
func _place() -> void:
	if board == null:
		return
	cell = minf(most_cell, _fit(edge + (0.0 if plain else MARGIN)))
	if not plain and cell < LEAST_CELL:
		cell = minf(LEAST_CELL, _fit(edge))
	if cell < 4.0:
		cell = 4.0
	origin = ((size - Vector2(board.w, board.h) * cell) / 2.0).floor()
	for c in buttons.size():
		buttons[c].position = origin + Vector2(c % board.w, c / board.w) * cell
		buttons[c].size = Vector2(cell, cell)
		buttons[c].focus_neighbor_left = buttons[c - 1].get_path() if c % board.w > 0 else buttons[c].get_path()
		buttons[c].focus_neighbor_right = buttons[c + 1].get_path() if c % board.w < board.w - 1 else buttons[c].get_path()
		if c >= board.w:
			buttons[c].focus_neighbor_top = buttons[c - board.w].get_path()
		if c < board.w * (board.h - 1):
			buttons[c].focus_neighbor_bottom = buttons[c + board.w].get_path()
	queue_redraw()
	placed.emit()


## The largest square with `free` room left round the land and its outer hedge.
func _fit(free: float) -> float:
	var room := size - Vector2(free, free) * 2.0
	return minf(room.x / (board.w + 2.0 * RIM), room.y / (board.h + 2.0 * RIM))


## The state changed. `laid` is a stretch that was just laid from square `from` (it draws itself), or -1.
func refresh(laid: int = -1, from: int = -1) -> void:
	if board == null:
		return
	_deg = board.degrees(road)
	for e in _grow.keys():
		if not road[e]:
			_grow.erase(e)
	if laid >= 0 and not still and road[laid]:
		_grow[laid] = [from, 0.0]
	if locked and _cart < 0.0:
		bright.fill(1.0)
	elif not locked:
		bright.fill(0.0)
		_cart = -1.0
	_wake()
	queue_redraw()


## A problem has just appeared: its marks swell once.
func pulse() -> void:
	if not still:
		_pulse = 0.5
		_wake()


## The road has just been finished: the cart drives once round it, and each field it reaches brightens. With
## nothing allowed to move, the fields brighten at once.
func drive() -> void:
	_deg = board.degrees(road)
	_ring = _round_trip()
	if still or _ring.is_empty():
		bright.fill(1.0)
		_cart = -1.0
	else:
		bright.fill(0.0)
		_cart = 0.0
		_wake()
	queue_redraw()


func driving() -> bool:
	return _cart >= 0.0


func _round_trip() -> PackedInt32Array:
	var out := PackedInt32Array()
	var start := -1
	for c in _deg.size():
		if _deg[c] == 2:
			start = c
			break
	if start < 0:
		return out
	var before := -1
	var c := start
	while out.size() <= _deg.size():
		out.append(c)
		var nxt := -1
		for e in board.of[c]:
			if road[e]:
				var o: int = board.ends[e].y if board.ends[e].x == c else board.ends[e].x
				if o != before:
					nxt = o
					break
		if nxt < 0:
			break
		before = c
		c = nxt
		if c == start:
			break
	return out


func _wake() -> void:
	var busy := not still and (not _grow.is_empty() or _cart >= 0.0 or _pulse > 0.0 or pointing >= 0 or coach >= 0)
	set_process(busy)


func _process(delta: float) -> void:
	_clock += delta
	for e in _grow.keys():
		_grow[e][1] += delta
		if _grow[e][1] >= GROW:
			_grow.erase(e)
	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - delta)
	if _cart >= 0.0:
		_cart += delta
		var reach := int(_cart / CART * _ring.size())
		for k in mini(reach + 1, _ring.size()):
			bright[board.field[_ring[k]]] = 1.0
		if _cart >= CART:
			_cart = -1.0
			bright.fill(1.0)
	_wake()
	queue_redraw()


# ── where things are ────────────────────────────────────────────────────────
func middle(c: int) -> Vector2:
	return origin + Vector2(c % board.w + 0.5, c / board.w + 0.5) * cell


func _rect(c: int) -> Rect2:
	return Rect2(origin + Vector2(c % board.w, c / board.w) * cell, Vector2(cell, cell))


## The square nearest to a point, also when the point lies outside the land.
func square_at(p: Vector2) -> int:
	var x := clampi(int(floorf((p.x - origin.x) / cell)), 0, board.w - 1)
	var y := clampi(int(floorf((p.y - origin.y) / cell)), 0, board.h - 1)
	return y * board.w + x


func _side(c: int, k: int) -> int:
	var x := c % board.w + SIDES[k].x
	var y := c / board.w + SIDES[k].y
	return y * board.w + x if x >= 0 and y >= 0 and x < board.w and y < board.h else -1


# ── the finger ──────────────────────────────────────────────────────────────
func _gui_input(e: InputEvent) -> void:
	if board == null or locked or plain:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_down = square_at(e.position)
			_at = _down
			_moved = false
			_press = e.position
		elif _down >= 0:
			var tapped: bool = not _moved and e.position.distance_to(_press) < cell * 0.35
			_down = -1
			if tapped:
				_tap(_press)
		accept_event()
	elif e is InputEventMouseMotion and _down >= 0:
		_drag_to(e.position)
		accept_event()


## The finger has moved. It is in a new square once it is well inside it, so a finger that trembles on a
## border lays nothing twice. A fast finger may skip squares: the stretches in between are asked for too.
func _drag_to(p: Vector2) -> void:
	var c := square_at(p)
	if c == _at:
		return
	var off := (p - middle(c)).abs()
	var inside := origin.x <= p.x and p.x <= origin.x + board.w * cell and origin.y <= p.y and p.y <= origin.y + board.h * cell
	if inside and maxf(off.x, off.y) > cell * 0.42:
		return
	_moved = true
	while _at != c:
		var dx := c % board.w - _at % board.w
		var dy := c / board.w - _at / board.w
		var nxt := _at + signi(dx) if absi(dx) >= absi(dy) and dx != 0 else _at + signi(dy) * board.w
		var was := _at
		_at = nxt
		stretch_asked.emit(was, nxt)
		if locked:
			_down = -1
			return


## A tap between two squares that a stretch joins lifts that stretch; any other tap chooses the square. Near
## the middle of a square choosing wins, also on the road: otherwise a road could not be walked on by taps.
func _tap(p: Vector2) -> void:
	var c := square_at(p)
	var d := p - middle(c)
	if maxf(absf(d.x), absf(d.y)) > cell * TAP_MIDDLE:
		var k := (1 if d.x > 0.0 else 3) if absf(d.x) > absf(d.y) else (2 if d.y > 0.0 else 0)
		var o := _side(c, k)
		if o >= 0 and road[board.between(c, o)]:
			stretch_asked.emit(c, o)
			return
	square_chosen.emit(c)


# ── drawing ─────────────────────────────────────────────────────────────────
func _draw() -> void:
	if board == null or cell <= 0.0 or pal.is_empty():
		return
	if _deg.size() != board.w * board.h:
		_deg = board.degrees(road)
	var hc := Display.high_contrast
	if layers & 1:
		_land(hc)
	if layers & 2:
		_marks_under()
		_lane(hc)
		_marks_over()
		_stones()  # last: no band, ring or diamond may hide a milestone or its tick
		if _cart >= 0.0:
			_draw_cart()


func _land(hc: bool) -> void:
	var hedge: Color = pal["ink"] if hc else pal["hedge"]
	var land := Rect2(origin, Vector2(board.w, board.h) * cell)
	_tablet(land.grow(cell * RIM), hedge, cell * 0.16)
	for c in board.w * board.h:
		var f: int = board.field[c]
		var base: Color = pal["plain"] if hc else pal["crop%d" % crops[f]]
		if not hc and bright[f] > 0.0:
			base = base.lerp(pal["sun"], 0.28 * bright[f])
		draw_rect(_rect(c), base)
		_crop(_rect(c), crops[f], pal["ink"] if hc else pal["mark%d" % crops[f]])
	_hedges(hedge, hc)
	for c in board.w * board.h:
		if _deg[c] == 0 and posts:
			var post: Color = pal["post"]
			post.a = 0.8 if hc else 0.42
			draw_circle(middle(c), maxf(1.6, cell * 0.04), post, true, -1.0, true)


func _tablet(r: Rect2, fill: Color, radius: float, edge: Color = Color(0, 0, 0, 0), wide: float = 0.0, hollow: bool = false) -> void:
	_box.bg_color = fill
	_box.draw_center = not hollow
	_box.border_color = edge
	_box.set_border_width_all(int(round(wide)))
	_box.set_corner_radius_all(int(radius))
	_box.anti_aliasing = true
	draw_style_box(_box, r)


## What grows in a square, as a pattern: every crop has its own, so no field is told from its neighbour by
## colour alone. Lines are placed by the land, not by the square, so they run on through a field.
func _crop(r: Rect2, crop: int, ink: Color) -> void:
	var thin := maxf(1.0, cell * 0.028)
	var p := r.position - origin
	match crop:
		0:  # pasture: tufts
			for k in 3:
				var at := r.position + Vector2(0.2 + 0.3 * k, 0.28 + 0.22 * ((k * 2 + int(p.x / cell) + int(p.y / cell)) % 3)) * cell
				draw_line(at, at + Vector2(-0.05, -0.09) * cell, ink, thin, true)
				draw_line(at, at + Vector2(0.05, -0.09) * cell, ink, thin, true)
		1:  # barley: fine slanting rows
			var gap := cell / 4.0
			var lo := p.x + p.y
			var k := ceilf(lo / gap + 0.01)
			while k * gap < lo + 2.0 * cell - 0.01:
				var sum := k * gap
				var xa := maxf(p.x, sum - p.y - cell)
				var xb := minf(p.x + cell, sum - p.y)
				draw_line(origin + Vector2(xa, sum - xa), origin + Vector2(xb, sum - xb), ink, thin, true)
				k += 1.0
		2:  # plough: furrows
			for k in 4:
				var y := r.position.y + (k + 0.5) * cell / 4.0
				draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), ink, thin * 1.5)
		3:  # orchard: trees in rows
			for k in 9:
				draw_circle(r.position + Vector2(k % 3 + 0.5, k / 3 + 0.5) * cell / 3.0, cell * 0.065, ink, true, -1.0, true)
		4:  # stubble: short broken rows
			for k in 4:
				var x := r.position.x + (k + 0.5) * cell / 4.0
				for j in 4:
					var y := r.position.y + (j + 0.2 + 0.25 * (k % 2)) * cell / 4.0
					draw_line(Vector2(x, y), Vector2(x, y + cell * 0.11), ink, thin * 1.3)
		_:  # meadow: flowers, as small crosses
			for k in 4:
				var at := r.position + Vector2(k % 2 + 0.5, k / 2 + 0.5) * cell / 2.0
				draw_line(at + Vector2(-0.06, 0) * cell, at + Vector2(0.06, 0) * cell, ink, thin, true)
				draw_line(at + Vector2(0, -0.06) * cell, at + Vector2(0, 0.06) * cell, ink, thin, true)


## A hedge wherever two squares of different fields meet: a dark band with lighter bushes along it.
func _hedges(hedge: Color, hc: bool) -> void:
	var wide := maxf(3.0, cell * HEDGE_WIDE)
	var bush: Color = pal["hedge_hi"]
	for e in board.ne:
		var a: int = board.ends[e].x
		var c: int = board.ends[e].y
		if board.field[a] == board.field[c]:
			continue
		var r := _rect(c)
		var from := r.position
		var to := r.position + (Vector2(0, cell) if c == a + 1 else Vector2(cell, 0))
		draw_line(from, to, hedge, wide)
		draw_circle(from, wide * 0.5, hedge, true, -1.0, true)
		draw_circle(to, wide * 0.5, hedge, true, -1.0, true)
		if not hc:
			var across := (to - from).orthogonal().normalized()
			for k in 3:
				draw_circle(from.lerp(to, (k * 2 + 1) / 6.0) + across * wide * (0.16 if k % 2 == 0 else -0.16), wide * 0.24, bush, true, -1.0, true)


func _field_edge(f: int, col: Color, wide: float, dashed: bool) -> void:
	for c in board.squares[f]:
		var r := _rect(c)
		var corners: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for k in 4:
			var o := _side(c, k)
			if o >= 0 and board.field[o] == f:
				continue
			if dashed:
				draw_dashed_line(corners[k], corners[(k + 1) % 4], col, wide, cell * 0.16, true, true)
			else:
				draw_line(corners[k], corners[(k + 1) % 4], col, wide, true)


func _dashed_ring(at: Vector2, radius: float, col: Color, wide: float) -> void:
	for k in 10:
		draw_arc(at, radius, TAU * k / 10.0, TAU * (k + 0.6) / 10.0, 6, col, wide, true)


## Marks that lie under the lane: what is wrong with a field, and the field the hint's reason looks at.
func _marks_under() -> void:
	var swell := 1.0 + 1.2 * _pulse
	for t in trouble:
		if t["kind"] in ["gates", "count", "under", "missed"]:
			var f: int = board.field[t["squares"][0]]
			_field_edge(f, pal["alarm_back"], cell * 0.11 * swell, false)
			_field_edge(f, pal["alarm"], cell * 0.075 * swell, true)
	if outline_field >= 0:
		_field_edge(outline_field, pal["hint_back"], cell * 0.12, false)
		_field_edge(outline_field, pal["hint"], cell * 0.06, false)
	if pointing >= 0 and subject_kind == "field" and subject >= 0 and subject < board.number.size():
		_field_edge(subject, pal["hint_back"], cell * 0.10, false)
		_field_edge(subject, pal["hint"], cell * 0.05, false)


## The lane: chalk with a dark edge, round at every corner. Drawn square by square, from the middle of each
## side the road leaves by.
func _lane(hc: bool) -> void:
	for pass_ in (LANE_HIGH if hc else LANE):
		var col: Color = pal[pass_[0]]
		var wide: float = cell * pass_[1]
		for c in board.w * board.h:
			if _deg[c] == 0:
				continue
			var ways: Array[Vector2] = []
			for k in 4:
				var o := _side(c, k)
				if o >= 0 and road[board.between(c, o)] and not _grow.has(board.between(c, o)):
					ways.append(Vector2(SIDES[k]))
			var m := middle(c)
			if ways.size() == 2 and ways[0].dot(ways[1]) == 0.0:
				var r := cell * 0.32
				var q := m + (ways[0] + ways[1]) * r
				var pts := PackedVector2Array([m + ways[0] * cell * 0.5])
				for k in 9:
					var t := PI * 0.5 * k / 8.0
					pts.append(q - ways[1] * r * cos(t) - ways[0] * r * sin(t))
				pts.append(m + ways[1] * cell * 0.5)
				draw_polyline(pts, col, wide, true)
			elif ways.size() == 2:
				draw_line(m + ways[0] * cell * 0.5, m + ways[1] * cell * 0.5, col, wide, true)
			else:
				for way in ways:
					draw_line(m + way * cell * 0.5, m, col, wide, true)
				if not ways.is_empty():
					draw_circle(m, wide * 0.5, col, true, -1.0, true)
		for e in _grow:
			var from: Vector2 = middle(_grow[e][0])
			var other: int = board.ends[e].y if board.ends[e].x == _grow[e][0] else board.ends[e].x
			var to := from.lerp(middle(other), clampf(_grow[e][1] / GROW, 0.0, 1.0))
			draw_line(from, to, col, wide, true)
			draw_circle(from, wide * 0.5, col, true, -1.0, true)
			draw_circle(to, wide * 0.5, col, true, -1.0, true)


## Milestones: a field's number on a stone in the corner of its first square, where two hedges meet. When
## the road passes through that many squares of the field, the stone turns dark and gets a tick. With Larger
## text the stone and its number are larger too.
func _stones() -> void:
	var big := 1.18 if Display.large_text and not plain else 1.0
	for f in board.number.size():
		var n: int = board.number[f]
		if n < 0:
			continue
		var reached: bool = board.count_in(f, _deg) == n
		var r := Rect2(_rect(Parish.stone_square(board, f)).position + Vector2(cell, cell) * 0.06, Vector2(cell, cell) * 0.37 * big)
		var face: Color = pal["stone_ink"] if reached else pal["stone"]
		var ink: Color = pal["stone"] if reached else pal["stone_ink"]
		_tablet(r, face, cell * 0.09, ink, maxf(1.0, cell * 0.025))
		var px := number_px()
		var text := str(n)
		var dims := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
		var at := r.get_center() + Vector2(-dims.x * 0.5, font.get_ascent(px) - font.get_height(px) * 0.5)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
		if reached:
			var b := r.position + Vector2(cell, cell) * 0.02
			var u := maxf(5.0, cell * 0.105)
			draw_circle(b, u, pal["stone"], true, -1.0, true)
			draw_arc(b, u, 0.0, TAU, 20, pal["stone_ink"], maxf(1.0, u * 0.22), true)
			draw_polyline(PackedVector2Array([b + Vector2(-0.5, 0.0) * u, b + Vector2(-0.12, 0.4) * u, b + Vector2(0.55, -0.42) * u]), pal["stone_ink"], maxf(1.4, u * 0.3), true)


## The size of a milestone's number.
func number_px() -> int:
	var big := 1.18 if Display.large_text and not plain else 1.0
	return int(clampf(cell * 0.33 * big, 9.0 if plain else 16.0, 36.0))


## Marks over the lane: a fork, a ring closed too early, two empty squares across a hedge; the square the
## hint's reason looks at; the stretch the hint names; the chosen square; the first lesson.
func _marks_over() -> void:
	var swell := 1.0 + 0.5 * _pulse
	for t in trouble:
		match t["kind"]:
			"fork", "facing":
				for c in t["squares"]:
					draw_arc(middle(c), cell * 0.40 * swell, 0.0, TAU, 32, pal["alarm_back"], cell * 0.11, true)
					_dashed_ring(middle(c), cell * 0.40 * swell, pal["alarm"], cell * 0.07)
			"ring":
				for c in t["squares"]:
					var m := middle(c)
					var u := cell * 0.13 * swell
					var gem := PackedVector2Array([m + Vector2(0, -u), m + Vector2(u, 0), m + Vector2(0, u), m + Vector2(-u, 0)])
					draw_colored_polygon(gem, pal["alarm"])
					gem.append(gem[0])
					draw_polyline(gem, pal["alarm_back"], maxf(1.5, cell * 0.04), true)
	var beat := 0.0 if still else 0.5 + 0.5 * sin(_clock * 4.0)
	if pointing >= 0:
		if subject_kind == "square" and subject >= 0 and subject < board.w * board.h:
			draw_arc(middle(subject), cell * 0.43, 0.0, TAU, 32, pal["hint_back"], cell * 0.10, true)
			draw_arc(middle(subject), cell * 0.43, 0.0, TAU, 32, pal["hint"], cell * 0.05, true)
		_capsule(pointing, cell * (0.30 + 0.04 * beat), pal["hint_back"], cell * 0.12)
		_capsule(pointing, cell * (0.30 + 0.04 * beat), pal["hint"], cell * 0.07)
	if selected >= 0:
		draw_arc(middle(selected), cell * 0.36, 0.0, TAU, 32, pal["lane_edge"], cell * 0.11, true)
		draw_arc(middle(selected), cell * 0.36, 0.0, TAU, 32, pal["lane"], cell * 0.05, true)
	if coach >= 0 and not locked:
		var a := middle(board.ends[coach].x)
		var c := middle(board.ends[coach].y)
		var t := 0.5 if still else fmod(_clock, 1.6) / 1.6
		var soft: Color = pal["lane"]
		soft.a = 0.55
		draw_line(a, c, soft, cell * 0.16, true)
		var way := (c - a).normalized()
		var tip := c + way * cell * 0.02
		draw_colored_polygon(PackedVector2Array([tip, tip - way * cell * 0.2 + way.orthogonal() * cell * 0.14, tip - way * cell * 0.2 - way.orthogonal() * cell * 0.14]), pal["lane_edge"])
		var finger := a.lerp(c, smoothstep(0.1, 0.9, t))
		draw_circle(finger, cell * 0.17, pal["lane"], true, -1.0, true)
		draw_arc(finger, cell * 0.17, 0.0, TAU, 28, pal["lane_edge"], maxf(1.5, cell * 0.04), true)
	if show_focus:
		for c in buttons.size():
			if buttons[c].has_focus():
				_tablet(_rect(c).grow(-cell * 0.05), Color(0, 0, 0, 0), cell * 0.12, pal["lane_edge"], maxf(3.0, cell * 0.08), true)
				_tablet(_rect(c).grow(-cell * 0.07), Color(0, 0, 0, 0), cell * 0.10, pal["lane"], maxf(1.5, cell * 0.035), true)


## A band round the two squares of a stretch.
func _capsule(e: int, reach: float, col: Color, wide: float) -> void:
	var a := middle(board.ends[e].x)
	var c := middle(board.ends[e].y)
	var r := Rect2(a, Vector2.ZERO).expand(c).grow(reach)
	_tablet(r, Color(0, 0, 0, 0), reach, col, wide, true)


func _draw_cart() -> void:
	var n := _ring.size()
	if n < 2:
		return
	var along := clampf(_cart / CART, 0.0, 1.0) * n
	var k := int(along) % n
	var a := middle(_ring[k])
	var c := middle(_ring[(k + 1) % n])
	var at := a.lerp(c, along - floorf(along))
	draw_set_transform(at, (c - a).angle())
	_tablet(Rect2(Vector2(-0.17, -0.11) * cell, Vector2(0.34, 0.22) * cell), pal["cart"], cell * 0.04, pal["lane_edge"], maxf(1.0, cell * 0.03))
	draw_rect(Rect2(Vector2(-0.10, -0.055) * cell, Vector2(0.14, 0.11) * cell), pal["lane"])
	draw_circle(Vector2(0.24, 0.0) * cell, cell * 0.065, pal["lane_edge"], true, -1.0, true)
	draw_set_transform(Vector2.ZERO, 0.0)
