extends Control
## One piece of glass beside its name, for the key on the help sheet.

const Glass = preload("res://scripts/glass.gd")
const P = preload("res://scripts/palette.gd")

var kind := 0
## A dashed ring: the last piece of its kind.
var alone := false


func _init(which: int = 0, ringed: bool = false) -> void:
	kind = which
	alone = ringed
	custom_minimum_size = Vector2(40, 40)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw() -> void:
	var c := size / 2.0
	draw_circle(c, 20.0, P.BED)
	Glass.draw_piece(self, c, 16.0, kind, kind * 5 + 2)
	if alone:
		for i in 8:
			draw_arc(c, 18.0, TAU * i / 8.0, TAU * (i + 0.55) / 8.0, 6, P.FOAM, 3.0, true)
