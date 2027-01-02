extends Button
## One shore on the home screen: a jar that fills as its ten trays are emptied, with the
## numbers of the trays beside it.

const Ui = preload("res://scripts/ui.gd")
const P = preload("res://scripts/palette.gd")

var done := 0
var of := 10
var shore := 0


func _init() -> void:
	# Numbers beside a drawn jar: never mirrored, or the range reads backwards.
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	text_direction = Control.TEXT_DIRECTION_LTR
	custom_minimum_size = Vector2(150, 64)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.dress(self, "plain")


func _draw() -> void:
	var jar := Rect2(10, 12, 30, size.y - 24)
	var rim := Rect2(jar.position.x + 5, jar.position.y - 5, jar.size.x - 10, 6)
	var glass := StyleBoxFlat.new()
	glass.bg_color = P.SHEET
	glass.border_color = P.INK
	glass.set_border_width_all(2)
	glass.set_corner_radius_all(9)
	draw_style_box(glass, jar)
	if done > 0:
		var h := (jar.size.y - 6) * float(done) / float(maxi(of, 1))
		var water := StyleBoxFlat.new()
		water.bg_color = P.GLASS[shore % P.GLASS.size()]
		water.set_corner_radius_all(6)
		draw_style_box(water, Rect2(jar.position.x + 3, jar.end.y - 3 - h, jar.size.x - 6, h))
	draw_rect(rim, P.INK)
