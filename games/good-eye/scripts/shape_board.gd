extends Control
## The page with one piece of cut paper and the line across it. Drawing, touch and the reveal;
## areas come from split_geometry.gd.
##
## Touch: drag across the page to draw the line; tap to slide the line under the finger; pull
## one of the two handles sideways to turn the line about the other. Nothing is cut here.

signal aim_changed
## A finished change of the line, with the line as it was before (for Undo).
signal line_changed(old_angle: float, old_offset: float)

const Feedback = preload("res://scripts/feedback.gd")
const Motion = preload("res://scripts/motion.gd")
const Geometry = preload("res://scripts/split_geometry.gd")
const P = preload("res://scripts/palette.gd")

const LIMIT := 0.26
const REST_GAP := 7.0
const DRAW_FROM := 14.0  # a finger that travels less than this is a tap
const HANDLE_REACH := 34.0
const EDGE := 20.0
const FILL := 0.49
const MAX_ZOOM := 1.5
const TEXTURE_SIDE := 128
const SHADOW_STEPS := [Vector2(1.5, 2.5), Vector2(3.0, 5.0), Vector2(4.5, 7.5)]
const DIRECTIONS := {"lower": Vector2.DOWN, "upper": Vector2.UP, "left": Vector2.LEFT, "right": Vector2.RIGHT}

enum Drag { NONE, PENDING, DRAW, PIVOT }

static var _gouache: ImageTexture = null

var shape := PackedVector2Array()
var angle_degrees := 0.0
var offset := 0.0
var revealed := false
## The exact half and the slice between it and the cut are drawn after the reveal.
var show_half := false
var colors: Dictionary = P.PAPERS[0]
var number_font: Font = null
var number_px := 20
## A moving example of the first stroke, until the player touches the page.
var coach := false:
	set(value):
		coach = value
		set_process(value and not coach_still)
		queue_redraw()
var coach_still := false
## Distance between the two revealed pieces in pixels, animated by reveal_split().
var reveal_gap := REST_GAP
## 0 to 1: the share of the numbers and of the slice that is shown.
var reveal_share := 1.0

var _zoom := 1.0
var _drag := Drag.NONE
var _press_at := Vector2.ZERO
var _handle := -1
var _pivot := Vector2.ZERO
var _before := Vector2.ZERO
var _coach_time := 0.0
var _reveal: Tween = null


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	set_process(coach and not coach_still)


func _process(delta: float) -> void:
	_coach_time = fmod(_coach_time + delta, 2.6)
	queue_redraw()


# ── the round ───────────────────────────────────────────────────────────────
func set_round(points: PackedVector2Array) -> void:
	shape = points
	var radius := 0.0
	for point in points:
		radius = maxf(radius, point.length())
	_zoom = clampf(FILL / maxf(radius, 0.01), 1.0, MAX_ZOOM)
	angle_degrees = 0.0
	offset = 0.0
	revealed = false
	_drag = Drag.NONE
	queue_redraw()


func set_line(angle: float, new_offset: float) -> void:
	if revealed:
		return
	# Past upright the angle starts again from the other end, and "above" becomes "below":
	# the place changes its sign so that the line itself stays where it is.
	var flipped := posmod(int(floorf((angle + 90.0) / 180.0)), 2) == 1
	angle_degrees = wrapf(angle + 90.0, 0.0, 180.0) - 90.0
	offset = clampf(-new_offset if flipped else new_offset, -LIMIT, LIMIT)
	queue_redraw()
	aim_changed.emit()


func rotate_line(by_degrees: float) -> void:
	set_line(angle_degrees + by_degrees, offset)


func move_line(by_amount: float) -> void:
	set_line(angle_degrees, offset + by_amount)


func measure() -> Dictionary:
	return Geometry.evaluate(shape, angle_degrees, offset)


## Signature moment: the pieces part along the seam while the two numbers run from 50 to
## what they are. duration 0 (reduced motion) shows the end at once.
func reveal_split(duration: float) -> void:
	if _reveal != null:
		_reveal.kill()
	if duration <= 0.0 or not is_inside_tree():
		reveal_share = 1.0
		set_reveal_gap(REST_GAP)
		return
	reveal_share = 0.0
	set_reveal_gap(0.0)
	_reveal = create_tween()
	_reveal.tween_method(set_reveal_gap, 0.0, REST_GAP, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_reveal.parallel().tween_method(_set_share, 0.0, 1.0, duration * 2.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func set_reveal_gap(value: float) -> void:
	reveal_gap = value
	queue_redraw()


func _set_share(value: float) -> void:
	reveal_share = value
	queue_redraw()


# ── page and shape coordinates ──────────────────────────────────────────────
## Pixels per shape unit. Small shapes are shown larger, so that every paper fills the page.
func _scale() -> float:
	return minf(size.x * 0.92, size.y * 0.93) * _zoom


func to_page(point: Vector2) -> Vector2:
	return size * 0.5 + point * _scale()


func to_shape(position: Vector2) -> Vector2:
	return (position - size * 0.5) / _scale()


func _screen_points(points: PackedVector2Array, shift: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var converted := PackedVector2Array()
	for point in points:
		converted.append(to_page(point) + shift)
	return converted


func _normal() -> Vector2:
	return Vector2.DOWN.rotated(deg_to_rad(angle_degrees))


## Where the line meets the inner edge of the page: the places of the two handles.
func handles() -> PackedVector2Array:
	var frame := Rect2(Vector2.ZERO, size).grow(-EDGE)
	var foot := to_page(_normal() * offset)
	var along := Vector2.RIGHT.rotated(deg_to_rad(angle_degrees))
	var near := -INF
	var far := INF
	for axis in 2:
		if absf(along[axis]) < 0.0001:
			continue
		var a: float = (frame.position[axis] - foot[axis]) / along[axis]
		var b: float = (frame.end[axis] - foot[axis]) / along[axis]
		near = maxf(near, minf(a, b))
		far = minf(far, maxf(a, b))
	return PackedVector2Array([foot + along * near, foot + along * far])


# ── touch ───────────────────────────────────────────────────────────────────
## Slides the line under `position` and keeps its angle.
func _set_from_pointer(position: Vector2) -> void:
	if _scale() >= 1.0:
		set_line(angle_degrees, to_shape(position).dot(_normal()))


## Lays the line through two places on the page.
func draw_through(from: Vector2, to: Vector2) -> void:
	if _scale() < 1.0 or from.distance_to(to) < 1.0:
		return
	var angle := wrapf(rad_to_deg((to - from).angle()) + 90.0, 0.0, 180.0) - 90.0
	set_line(angle, to_shape(from).dot(Vector2.DOWN.rotated(deg_to_rad(angle))))


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
		Feedback.arm()  # a finger landed: feedback may play (QA S2)
	# Godot sends a mouse event for the first finger as well; a second finger does nothing.
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin(event.position)
		else:
			_finish(event.position, event.canceled)
		accept_event()
	elif event is InputEventMouseMotion and _drag != Drag.NONE:
		_follow(event.position)
		accept_event()


func _begin(position: Vector2) -> void:
	if revealed:
		return
	coach = false
	_drag = Drag.PENDING
	_press_at = position
	_before = Vector2(angle_degrees, offset)
	_handle = -1
	var ends := handles()
	for i in 2:
		if ends[i].distance_to(position) <= HANDLE_REACH:
			_handle = i
			_pivot = ends[1 - i]
	Motion.touch_ring(self, position, Color(P.INK, 0.5))


func _follow(position: Vector2) -> void:
	if _drag == Drag.PENDING and position.distance_to(_press_at) >= DRAW_FROM:
		_drag = Drag.DRAW
		if _handle >= 0:
			# Sideways from a handle turns the line; inwards from it is a new stroke.
			var inward := (_pivot - _press_at).normalized()
			var travel := position - _press_at
			if absf(travel.dot(inward)) < absf(travel.cross(inward)):
				_drag = Drag.PIVOT
	if _drag == Drag.DRAW and position.distance_to(_press_at) < DRAW_FROM:
		set_line(_before.x, _before.y)  # back at the start: no stroke, the old line
	elif _drag == Drag.DRAW:
		draw_through(_press_at, position)
	elif _drag == Drag.PIVOT:
		draw_through(_pivot, position)


func _finish(position: Vector2, canceled: bool) -> void:
	var was := _drag
	_drag = Drag.NONE
	if was == Drag.NONE or revealed:
		return
	if canceled:
		set_line(_before.x, _before.y)
		return
	if was == Drag.PENDING and _handle < 0:
		_set_from_pointer(position)
	if not is_equal_approx(_before.x, angle_degrees) or not is_equal_approx(_before.y, offset):
		line_changed.emit(_before.x, _before.y)


# ── drawing ─────────────────────────────────────────────────────────────────
## Dry brush strokes of gouache as a light and dark tile, tinted by the paper.
static func gouache() -> ImageTexture:
	if _gouache != null:
		return _gouache
	var image := Image.create(TEXTURE_SIDE, TEXTURE_SIDE, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261231
	for y in TEXTURE_SIDE:
		var stroke := rng.randf_range(0.93, 1.0)
		for x in TEXTURE_SIDE:
			var tone := stroke - 0.03 * rng.randf() * rng.randf()
			image.set_pixel(x, y, Color(tone, tone, tone))
	_gouache = ImageTexture.create_from_image(image)
	return _gouache


func _paint(points: PackedVector2Array, fill: Color, shift: Vector2 = Vector2.ZERO) -> void:
	if points.size() < 3:
		return
	for step in SHADOW_STEPS:
		draw_colored_polygon(_screen_points(points, shift + step), Color(P.INK, 0.09))
	var mapped := _screen_points(points, shift)
	var uvs := PackedVector2Array()
	for point in points:
		uvs.append(point.rotated(0.5) * 2.2)
	draw_polygon(mapped, PackedColorArray([fill]), uvs, gouache())
	mapped.append(mapped[0])
	draw_polyline(mapped, fill, 1.5, true)


func _draw() -> void:
	if shape.size() < 3:
		return
	var cut := measure()
	if revealed and cut.get("valid", false):
		_draw_pieces(cut)
		return
	_paint(shape, colors["paper"])
	_draw_line()
	if coach:
		_draw_coach()


func _draw_line() -> void:
	var ends := handles()
	if coach:  # the example stroke leads, the real line waits in the background
		draw_line(ends[0], ends[1], Color(P.INK, 0.25), 2.0, true)
		return
	draw_line(ends[0], ends[1], P.INK, 2.0, true)
	# Across the paper the line is the thread of the icon.
	var inside := chord()
	if inside.size() == 2:
		draw_line(inside[0], inside[1], colors["thread"], 6.0, true)
	for i in 2:
		var held := _drag == Drag.PIVOT and i == _handle
		draw_circle(ends[i], 13.0 if held else 11.0, P.INK, true, -1.0, true)
		draw_circle(ends[i], 5.0, P.PAGE, true, -1.0, true)


## The part of the line that lies on the paper, in page coordinates; empty when it misses.
func chord() -> PackedVector2Array:
	var normal := _normal()
	var hits: Array[Vector2] = []
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var da := a.dot(normal) - offset
		var db := b.dot(normal) - offset
		if (da < 0.0) != (db < 0.0):
			hits.append(to_page(a.lerp(b, da / (da - db))))
	return PackedVector2Array(hits) if hits.size() == 2 else PackedVector2Array()


func _draw_pieces(cut: Dictionary) -> void:
	var normal: Vector2 = cut["normal"]
	var gap := normal * reveal_gap
	_paint(cut["part_a"], colors["paper"], gap)
	_paint(cut["part_b"], colors["light"], -gap)
	if show_half:
		_draw_missing_slice(gap if float(cut["percent_a"]) > 50.0 else -gap)
	var shown_a := lerpf(50.0, float(cut["percent_a"]), reveal_share)
	_draw_number(cut["part_a"], shown_a, gap, normal)
	_draw_number(cut["part_b"], 100.0 - shown_a, -gap, -normal)


## The slice between the cut and the exact half at the same angle, in the colour of the thread,
## closed off by the half line.
func _draw_missing_slice(shift: Vector2) -> void:
	var slice := Geometry.missing_slice(shape, angle_degrees, offset)
	if slice.size() >= 3 and reveal_share > 0.0:
		draw_colored_polygon(_screen_points(slice, shift), Color(colors.get("slice", colors["thread"]), reveal_share))
	var half := Geometry.half_offset(shape, angle_degrees)
	var foot := to_page(_normal() * half) + shift
	var along := Vector2.RIGHT.rotated(deg_to_rad(angle_degrees)) * 2000.0
	for piece in Geometry2D.intersect_polyline_with_polygon(
			PackedVector2Array([foot - along, foot + along]), _screen_points(shape, shift)):
		if piece.size() >= 2:
			var from: Vector2 = piece[0]
			var to: Vector2 = piece[piece.size() - 1]
			var out := (to - from).normalized() * 12.0 * reveal_share
			draw_line(from - out, to + out, Color(P.INK, reveal_share), 3.0, true)


## A percentage on an ink pill, pushed away from the seam so that it stays clear of the slice.
func _draw_number(points: PackedVector2Array, percent: float, shift: Vector2, away: Vector2) -> void:
	if points.size() < 3 or number_font == null:
		return
	var mean := Vector2.ZERO
	for point in points:
		mean += point / float(points.size())
	var text := "%.1f%%" % percent
	var box := number_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, number_px) + Vector2(number_px, 8)
	var centre := to_page(mean) + shift + away * 12.0
	var frame := Rect2(centre - box * 0.5, box)
	frame.position = frame.position.clamp(Vector2(4, 4), (size - box - Vector2(4, 4)).max(Vector2(4, 4)))
	var pill := StyleBoxFlat.new()
	pill.bg_color = P.INK
	pill.set_corner_radius_all(int(box.y * 0.5))
	draw_style_box(pill, frame)
	draw_string(number_font, Vector2(frame.position.x + number_px * 0.5, frame.get_center().y + number_px * 0.36), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, number_px, P.WHITE)


## A finger's dot that draws a slanted line over the paper again and again.
func _draw_coach() -> void:
	var from := to_page(Vector2(-0.40, 0.22))
	var to := to_page(Vector2(0.40, -0.22))
	var share := 1.0 if coach_still else smoothstep(0.15, 0.7, _coach_time / 2.6)
	var tip := from.lerp(to, share)
	if from.distance_to(tip) > 2.0:
		draw_dashed_line(from, tip, P.INK, 3.0, 10.0, true)
	draw_circle(tip, 17.0, Color(P.PAGE, 0.9), true, -1.0, true)
	draw_arc(tip, 17.0, 0.0, TAU, 40, P.INK, 3.0, true)
	draw_circle(tip, 6.0, P.INK, true, -1.0, true)
