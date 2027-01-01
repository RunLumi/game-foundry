extends Control
## The town from above: every square a street, houses and trees on the corners between them, a numbered
## stop at both ends of each line. A finger drawn from a stop lays a track, with a tram at its head.
## When a line is joined its tram runs along it; when the town is done they all do. Shows a state and
## tells where the finger is; changes nothing in the game. One invisible button per square serves the
## keyboard and screen readers.

const P = preload("res://scripts/palette.gd")
const Icons = preload("res://scripts/icons.gd")
const Rules = preload("res://scripts/rules.gd")
const Display = preload("res://scripts/display.gd")
const Look = preload("res://scripts/fonts.gd")

signal pressed_at(cell: int)
signal moved_to(cell: int)
signal released

const PAD := 7.0
const LEAST_CELL := 30.0
const MOST_CELL := 84.0
const TRACK := 0.50  # width of a track, in squares
const RUN_CELLS_S := 14.0  # squares a tram passes in a second
const PARADE_S := 3.6
const TRIP_S := 2.6
const COACH_S := TRIP_S * 4.0  # then the pointer waits at the number

var level: Dictionary = {}
var lines: Array = []
var cells: Array[Button] = []
var still := false  # reduced motion: no tram moves by itself
var solved := false
var picture := false  # a small drawing in the "?" sheet
var houses := true  # off for the ground of the store art (tools/render_art.gd)
var held := Vector2i(-1, 0)  # the line and arm under the finger
var hint_cells: Array = []
var crossed: Array = []
var bare: Array = []  # empty squares to point at
var coach: Array = []  # two squares a pointer travels between

var _side := 40.0
var _origin := Vector2.ZERO
var _finger := Vector2.INF
var _last := -1
var _runs := {}  # line -> seconds since its tram left
var _parade := INF
var _beat := 0.0
var _digits: Font = Look.display()
var _ways := {}  # line, arm and squares -> drawn track, kept between frames


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	clip_contents = false
	resized.connect(_measure)
	set_process(false)


func open(new_level: Dictionary, new_lines: Array) -> void:
	level = new_level
	_runs = {}
	_parade = INF
	_ways = {}
	_finger = Vector2.INF
	for cell in cells:
		remove_child(cell)
		cell.queue_free()
	cells.clear()
	for c in int(level["w"]) * int(level["h"]):
		var b := Button.new()
		b.flat = true
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for item in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(item, StyleBoxEmpty.new())
		var ring := StyleBoxFlat.new()
		ring.bg_color = P.CLEAR
		ring.border_color = P.TEXT
		ring.set_border_width_all(3)
		ring.set_corner_radius_all(8)
		b.add_theme_stylebox_override("focus", ring)
		b.pressed.connect(_key_press.bind(c))
		add_child(b)
		cells.append(b)
	_measure()
	show_lines(new_lines)


func _key_press(cell: int) -> void:
	pressed_at.emit(cell)
	released.emit()


func show_lines(new_lines: Array) -> void:
	lines = new_lines
	queue_redraw()


## The height this town needs at a width.
func height_for(width: float, room: float) -> float:
	if level.is_empty():
		return room
	var side := clampf(minf((width - PAD * 2.0) / level["w"], (room - PAD * 2.0) / level["h"]), LEAST_CELL, MOST_CELL)
	return side * level["h"] + PAD * 2.0


func _measure() -> void:
	if level.is_empty():
		return
	_side = minf(MOST_CELL, minf((size.x - PAD * 2.0) / level["w"], (size.y - PAD * 2.0) / level["h"]))
	_origin = ((size - Vector2(level["w"], level["h"]) * _side) * 0.5).floor()
	_ways = {}
	for c in cells.size():
		cells[c].position = _origin + Vector2(c % int(level["w"]), c / int(level["w"])) * _side
		cells[c].size = Vector2(_side, _side)
	queue_redraw()


func spot(cell: int) -> Vector2:
	return _origin + Vector2(cell % int(level["w"]) + 0.5, cell / int(level["w"]) + 0.5) * _side


## The square under a point, -1 outside the town.
func cell_at(at: Vector2) -> int:
	var p := (at - _origin) / _side
	if p.x < 0.0 or p.y < 0.0 or p.x >= level["w"] or p.y >= level["h"]:
		return -1
	return int(p.y) * int(level["w"]) + int(p.x)


# ── the finger ──────────────────────────────────────────────────────────────
func _gui_input(event: InputEvent) -> void:
	if picture or level.is_empty():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			_last = cell_at(event.position)
			if _last >= 0:
				_finger = event.position
				pressed_at.emit(_last)
		else:
			let_go()
	elif event is InputEventMouseMotion and _finger != Vector2.INF:
		accept_event()
		_follow(event.position)


func let_go() -> void:
	if _finger != Vector2.INF:
		_finger = Vector2.INF
		queue_redraw()
		released.emit()


## Every square on the way counts, also under a quick finger. A new square is taken a little inside
## its edge, so a finger on the border does not flicker between two.
func _follow(to: Vector2) -> void:
	var from := _finger
	_finger = to
	var parts := maxi(1, ceili(from.distance_to(to) / (_side * 0.2)))
	for i in range(1, parts + 1):
		var at := from.lerp(to, float(i) / parts)
		var inside := Vector2(clampf(at.x, _origin.x + 1.0, _origin.x + _side * level["w"] - 1.0),
			clampf(at.y, _origin.y + 1.0, _origin.y + _side * level["h"] - 1.0))
		var cell := cell_at(inside)
		var off := (inside - spot(cell)).abs()
		if cell != _last and maxf(off.x, off.y) < _side * 0.42:
			_last = cell
			moved_to.emit(cell)
			if _finger == Vector2.INF:
				return
	queue_redraw()


# ── movement ────────────────────────────────────────────────────────────────
func send_tram(k: int) -> void:
	if not still:
		_runs[k] = 0.0
		set_process(true)


func parade() -> void:
	if not still:
		_runs = {}
		_parade = 0.0
		set_process(true)


## Under a sheet nothing moves.
func rest() -> void:
	_runs = {}
	_parade = INF
	_beat = COACH_S
	set_process(false)
	queue_redraw()


func set_coach(way: Array) -> void:
	if way != coach:
		_beat = 0.0
	coach = way
	if not way.is_empty() and not still and _beat < COACH_S:
		set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_beat += delta
	for k in _runs.keys():
		_runs[k] += delta
		if k >= lines.size() or not Rules.is_joined(lines[k]) or _runs[k] * RUN_CELLS_S > lines[k][0].size() + 2:
			_runs.erase(k)
	if _parade < INF:
		_parade += delta
		if _parade > PARADE_S or not solved:
			_parade = INF
	if _runs.is_empty() and _parade == INF and (coach.is_empty() or still or _beat >= COACH_S):
		set_process(false)
	queue_redraw()


# ── drawing ─────────────────────────────────────────────────────────────────
func _draw() -> void:
	if level.is_empty():
		return
	_draw_streets()
	for k in lines.size():
		for arm in 2:
			if lines[k][arm].size() > 1:
				_draw_track(k, arm)
	_draw_houses()
	_draw_marks()
	for k in lines.size():
		for arm in 2:
			_draw_stop(k, level["stops"][k][arm])
	_draw_trams()
	_draw_pointer()


func _draw_streets() -> void:
	var w: int = level["w"]
	var h: int = level["h"]
	var plate := StyleBoxFlat.new()
	plate.bg_color = P.SEAM if not Display.high_contrast else P.TEXT
	plate.set_corner_radius_all(12)
	draw_style_box(plate, Rect2(_origin - Vector2(PAD, PAD) * 0.7, Vector2(w, h) * _side + Vector2(PAD, PAD) * 1.4))
	var stone := StyleBoxFlat.new()
	stone.bg_color = P.STREET if not Display.high_contrast else P.CARD
	stone.set_corner_radius_all(int(_side * 0.12))
	var grown := StyleBoxFlat.new()  # a square that is still to get a track, when the page points at it
	grown.bg_color = P.CARD
	grown.border_color = P.WARN
	grown.set_border_width_all(3)
	grown.set_corner_radius_all(int(_side * 0.12))
	for c in w * h:
		var box := Rect2(_origin + Vector2(c % w, c / w) * _side, Vector2(_side, _side)).grow(-maxf(0.8, _side * 0.02))
		draw_style_box(grown if c in bare else stone, box)
	# Tint under the tracks: whose street it is can be seen past the finger.
	for k in lines.size():
		var tint := Color(P.line(k), 0.20)
		for arm in lines[k]:
			if arm.size() > 1:
				for c in arm:
					draw_rect(Rect2(_origin + Vector2(c % w, c / w) * _side, Vector2(_side, _side)).grow(-maxf(0.8, _side * 0.02)), tint)


## Houses and trees stand on the inner corners, where no track ever runs; the same town every time.
func _draw_houses() -> void:
	if _side < 24.0 or not houses:
		return
	var w: int = level["w"]
	for y in range(1, int(level["h"])):
		for x in range(1, w):
			var kind := (x * 7 + y * 13 + x * y * 5 + int(level["stops"][0][0])) % 9
			var c := _origin + Vector2(x, y) * _side
			var u := _side * 0.145
			draw_circle(c + Vector2(u * 0.3, u * 0.4), u * 1.05, Color(P.TEXT, 0.16), true, -1.0, true)
			if kind in [0, 3, 4, 7]:
				draw_circle(c, u, P.TREE, true, -1.0, true)
				draw_circle(c - Vector2(u, u) * 0.25, u * 0.5, P.TREE_LIGHT, true, -1.0, true)
			else:
				var roof: Color = P.ROOFS[kind % P.ROOFS.size()]
				var box := Rect2(c - Vector2(u, u) * 0.95, Vector2(u, u) * 1.9)
				draw_rect(box, roof)
				if kind % 2 == 0:
					draw_rect(Rect2(box.position, Vector2(box.size.x, box.size.y * 0.5)), roof.lightened(0.18))
				else:
					draw_rect(Rect2(box.position, Vector2(box.size.x * 0.5, box.size.y)), roof.lightened(0.18))
				draw_circle(c, u * 0.26, P.CARD, true, -1.0, true)


## The middle of a track with round bends.
func _way(k: int, arm: int) -> PackedVector2Array:
	var squares: Array = lines[k][arm]
	var key := "%d.%d.%s" % [k, arm, str(squares)]
	if _ways.has(key):
		return _ways[key]
	if _ways.size() > 160:
		_ways = {}
	var out := PackedVector2Array([spot(squares[0])])
	for i in range(1, squares.size() - 1):
		var a := spot(squares[i - 1])
		var b := spot(squares[i])
		var c := spot(squares[i + 1])
		if (b - a).is_equal_approx(c - b):
			out.append(b)
			continue
		var from := a.lerp(b, 0.58)
		var to := c.lerp(b, 0.58)
		for s in 7:
			var t := s / 6.0
			out.append(from.lerp(b, t).lerp(b.lerp(to, t), t))
	out.append(spot(squares[-1]))
	_ways[key] = out
	return out


func _draw_track(k: int, arm: int) -> void:
	var way := _way(k, arm)
	var wide := _side * TRACK
	var color := P.line(k)
	draw_polyline(way, color, wide, true)
	for end in [way[0], way[-1]]:
		draw_circle(end, wide * 0.5, color, true, -1.0, true)
	if _side < 20.0:
		return
	for by in [-1.0, 1.0]:
		draw_polyline(_beside(way, by * wide * 0.2), Color(P.RAIL, 0.9), maxf(1.2, _side * 0.035), true)
	if Display.high_contrast and _side >= 30.0:  # the number again along the way
		var squares: Array = lines[k][arm]
		for i in range(2, squares.size() - 1, 2):
			_number(spot(squares[i]), k, _side * 0.3, true)


static func _beside(way: PackedVector2Array, by: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in way.size():
		var along := (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]).normalized()
		out.append(way[i] + along.orthogonal() * by)
	return out


## A round plate with the number of the line; the white edge tells it from a track.
func _draw_stop(k: int, cell: int) -> void:
	var c := spot(cell)
	var r := _side * 0.38
	draw_circle(c + Vector2(0, r * 0.1), r * 1.06, Color(P.TEXT, 0.25), true, -1.0, true)
	draw_circle(c, r, P.RAIL, true, -1.0, true)
	draw_circle(c, r * 0.86, P.line(k), true, -1.0, true)
	_number(c, k, _side * 0.46, false)


func _number(c: Vector2, k: int, px: float, plate: bool) -> void:
	var text := str(k + 1)
	var font_px := maxi(8, int(px))
	var wide := _digits.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x
	if plate:
		draw_circle(c, px * 0.62, P.line(k), true, -1.0, true)
	draw_string(_digits, c + Vector2(-wide * 0.5, font_px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, P.ON_LEAD)


func _draw_trams() -> void:
	if picture or _side < 24.0:
		return
	for k in lines.size():
		if solved or Rules.is_joined(lines[k]):
			if not (_runs.has(k) or _parade < INF) :
				continue
			var way := _way(k, 0)
			var length := _length(way)
			var gone: float = _runs[k] * RUN_CELLS_S * _side if _runs.has(k) else _ease(pingpong(_parade / PARADE_S * 2.0, 1.0)) * length
			_draw_tram(way, clampf(gone, _side * 0.62, maxf(_side * 0.62, length - _side * 0.62)), k)
			continue
		for arm in 2:
			if lines[k][arm].size() > 1:
				var way := _way(k, arm)
				_draw_tram(way, _length(way) - _side * 0.12, k, held == Vector2i(k, arm))


static func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


static func _length(way: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, way.size()):
		total += way[i].distance_to(way[i - 1])
	return total


static func _point(way: PackedVector2Array, gone: float) -> Vector2:
	for i in range(1, way.size()):
		var part := way[i].distance_to(way[i - 1])
		if gone <= part and part > 0.0:
			return way[i - 1].lerp(way[i], gone / part)
		gone -= part
	return way[-1]


## A white tram with a band in the color of its line, seen from above.
func _draw_tram(way: PackedVector2Array, gone: float, k: int, big: bool = false) -> void:
	var half := _side * 0.27
	var nose := _point(way, gone + half)
	var tail := _point(way, maxf(0.0, gone - half))
	var along := (nose - tail).normalized() if nose.distance_to(tail) > 0.5 else Vector2.RIGHT
	draw_set_transform((nose + tail) * 0.5, along.angle(), Vector2.ONE * (1.18 if big else 1.0))
	var body := Rect2(-half, -_side * 0.165, half * 2.0, _side * 0.33)
	var box := StyleBoxFlat.new()
	box.bg_color = P.ON_LEAD
	box.border_color = P.TEXT
	box.set_border_width_all(maxi(1, int(_side * 0.04)))
	box.set_corner_radius_all(int(_side * 0.11))
	draw_style_box(box, body)
	draw_rect(Rect2(-half * 0.55, -_side * 0.06, half * 1.1, _side * 0.12), P.line(k))
	draw_circle(Vector2(half * 0.78, 0), _side * 0.035, Color("#FFC94D"), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)


func _draw_marks() -> void:
	for c in crossed:
		draw_circle(spot(c), _side * 0.3, P.CARD, true, -1.0, true)
		Icons.cross(self, spot(c), _side, P.WARN, 0.17)
	for c in hint_cells:
		draw_arc(spot(c), _side * 0.42, 0.0, TAU, 40, P.CARD, maxf(6.0, _side * 0.17), true)
		draw_arc(spot(c), _side * 0.42, 0.0, TAU, 40, P.TEXT, maxf(3.0, _side * 0.08), true)


## A pale fingertip that goes from a stop to its twin along the right way, on the first board only.
func _draw_pointer() -> void:
	if coach.size() < 2:
		return
	var way := PackedVector2Array(coach.map(spot))
	var share := 0.0 if still or _beat >= COACH_S else clampf(fmod(_beat, TRIP_S) / 1.8, 0.0, 1.0)
	var at := _point(way, _length(way) * _ease(share))
	draw_circle(at, _side * 0.30, Color(P.CARD, 0.75), true, -1.0, true)
	draw_arc(at, _side * 0.30, 0.0, TAU, 36, P.TEXT, 2.5, true)
