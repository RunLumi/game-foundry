extends Button
## One place the picked piece can go to: a dot in the middle of where it would stand.

const RADIUS := 0.17

var pal: Dictionary = {}
var piece := 0
var anchor := 0
var _unit := 60.0


func _init() -> void:
	flat = true
	z_index = 2
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(k, StyleBoxEmpty.new())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func setup(p: Dictionary, i: int, a: int) -> void:
	pal = p
	piece = i
	anchor = a
	name = "Place%d" % a


func place(u: float, at: Vector2, dims: Vector2) -> void:
	_unit = u
	size = Vector2.ONE * maxf(44.0, minf(u, 60.0))
	position = at + (dims - size) / 2.0
	queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	var r := clampf(_unit * RADIUS, 9.0, 15.0)
	draw_circle(c, r * 1.45, Color(pal["paper"], 0.95), true, -1.0, true)
	draw_circle(c, r, pal["mark"], true, -1.0, true)
	draw_circle(c, r * 0.36, pal["paper"], true, -1.0, true)
	if has_focus(true):
		draw_arc(c, r * 1.8, 0, TAU, 40, pal["mark"], 3.0, true)
