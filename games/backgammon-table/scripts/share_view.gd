extends Control
## One line of "What decided it": a bar that grows from the middle, right when it helped you
## (gold, plain) and left when it hurt you (ebony, hatched). The number stands beside it.

const INK := Color("#2A1A12")
const GOLD := Color("#E3B04B")
const EBONY := Color("#1D1109")
const RING := Color("#E9DCC3")
const LINE := Color("#A58A6C")
const FULL := 60.0   # a bar this many chances long fills its half

var amount := 0


func setup(n: int) -> void:
	amount = n
	custom_minimum_size = Vector2(90, 26)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR


func _draw() -> void:
	var mid := size.x / 2.0
	draw_line(Vector2(0, size.y / 2.0), Vector2(size.x, size.y / 2.0), LINE, 1.5)
	var w := minf(absf(amount) / FULL, 1.0) * (mid - 2.0)
	if amount != 0:
		var r := Rect2(mid if amount > 0 else mid - w, 3, w, size.y - 6)
		draw_rect(r, GOLD if amount > 0 else EBONY)
		if amount < 0:
			var x := r.position.x + 5.0
			while x < r.end.x - 1.0:
				draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), RING, 1.2)
				x += 6.0
		draw_rect(r, INK, false, 1.5)
	draw_line(Vector2(mid, 0), Vector2(mid, size.y), INK, 2.0)
