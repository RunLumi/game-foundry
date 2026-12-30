extends Control
## Small drawn signs for the keys: an iPhone leaves many typed symbols blank, so none is typed.
## kind: "undo" (arrow turning back), "bulb" (hint).

const P = preload("res://scripts/palette.gd")

var kind := "undo"
var ink := Color.BLACK
var glow := Color.WHITE


static func on(b: Button, sign_kind: String, color: Color, fill: Color) -> Control:
	var c: Control = load("res://scripts/icons.gd").new()
	c.kind = sign_kind
	c.ink = color
	c.glow = fill
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(c)
	return c


## A small gold arrowhead standing on `foot`, pointing up.
static func pointer(on: Control, foot: Vector2, half: float) -> void:
	var tri := PackedVector2Array([foot + Vector2(-half, 0), foot + Vector2(half, 0), foot + Vector2(0, -half * 1.3)])
	on.draw_colored_polygon(tri, P.SUN)
	tri.append(tri[0])
	on.draw_polyline(tri, P.INK, 1.6, true)


func _draw() -> void:
	var o := size * 0.5
	var u := minf(size.x, size.y) / 58.0
	if kind == "undo":
		var c := o + Vector2(1, 3) * u
		draw_arc(c, 11 * u, deg_to_rad(-150), deg_to_rad(110), 28, ink, 3.4 * u, true)
		var tip := c + Vector2.from_angle(deg_to_rad(-150)) * 11 * u
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-6, 5) * u, tip + Vector2(-3, -9) * u, tip + Vector2(8, 0) * u]), ink)
		return
	var b := o + Vector2(0, -4) * u
	for k in 5:
		var way := Vector2.from_angle(deg_to_rad(-90 + (k - 2) * 42))
		draw_line(b + way * 15.5 * u, b + way * 20 * u, ink, 2.4 * u, true)
	draw_circle(b, 10.5 * u, glow, true, -1.0, true)
	draw_arc(b, 10.5 * u, deg_to_rad(125), deg_to_rad(415), 32, ink, 2.6 * u, true)
	for y in [10.0, 14.5]:
		draw_line(b + Vector2(-5, y) * u, b + Vector2(5, y) * u, ink, 2.6 * u, true)
	draw_line(b + Vector2(-2.5, 18.5) * u, b + Vector2(2.5, 18.5) * u, ink, 2.6 * u, true)
