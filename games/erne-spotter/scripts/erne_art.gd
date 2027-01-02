extends Control
## The erne itself: a white-tailed sea eagle in flight, drawn in code (no picture files). Used on
## the finished-corner sheet and for the one glide across the screen when a corner closes.

var body := Color("#5b4330")
var head := Color("#c9b18d")
var tail := Color("#ffffff")
var beak := Color("#f4b93a")
var line := Color("#12242e")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(150, 70)


func _draw() -> void:
	var k := minf(size.x / 150.0, size.y / 70.0)
	var o := (size - Vector2(150, 70) * k) / 2.0
	var p := func(list: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for v in list:
			out.append(o + (v as Vector2) * k)
		return out
	# Wings, broad and fingered at the ends.
	_shape(p.call([Vector2(62, 34), Vector2(44, 16), Vector2(22, 8), Vector2(2, 9), Vector2(14, 14),
		Vector2(4, 18), Vector2(18, 21), Vector2(10, 27), Vector2(28, 30), Vector2(48, 40), Vector2(66, 44)]), body)
	_shape(p.call([Vector2(84, 34), Vector2(102, 16), Vector2(124, 8), Vector2(148, 9), Vector2(135, 14),
		Vector2(146, 18), Vector2(131, 21), Vector2(140, 27), Vector2(121, 30), Vector2(100, 40), Vector2(82, 44)]), body)
	_shape(p.call([Vector2(62, 34), Vector2(73, 28), Vector2(86, 34), Vector2(83, 50), Vector2(73, 55), Vector2(64, 50)]), body)
	# The white wedge of a tail that names the bird.
	_shape(p.call([Vector2(66, 50), Vector2(73, 53), Vector2(81, 50), Vector2(86, 66), Vector2(73, 69), Vector2(61, 66)]), tail)
	# Head and the heavy yellow beak.
	_shape(p.call([Vector2(66, 32), Vector2(68, 21), Vector2(76, 18), Vector2(82, 22), Vector2(80, 33), Vector2(73, 36)]), head)
	_shape(p.call([Vector2(81, 21), Vector2(92, 24), Vector2(91, 31), Vector2(86, 28), Vector2(81, 28)]), beak)
	draw_circle(o + Vector2(76, 24) * k, 1.8 * k, line)


func _shape(points: PackedVector2Array, colour: Color) -> void:
	draw_colored_polygon(points, colour)
	var closed := points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, line, 1.5, true)
