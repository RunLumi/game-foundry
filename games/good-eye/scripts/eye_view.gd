extends Control
## The latest first cuts of one kind as strokes on a paper: the thick line is the exact half,
## each thin stroke lies where the seam fell, the triangle marks the average.

const P = preload("res://scripts/palette.gd")
const FULL := 10.0  # points off half at the edge of the paper

var _cuts: Array = []
var _axis := "flat"
var _paper: Dictionary = P.PAPERS[0]


func setup(cuts: Array, axis: String, paper: Dictionary) -> void:
	_cuts = cuts
	_axis = axis
	_paper = paper
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


## Pixels from the middle for a signed error. A larger lower (right) piece means that the
## seam lay too high (too far left).
static func place(signed: float, reach: float) -> float:
	return -clampf(signed / FULL, -1.0, 1.0) * reach


func _draw() -> void:
	var side := minf(size.y, size.x)
	var frame := Rect2((size - Vector2(side, side)) * 0.5, Vector2(side, side))
	draw_rect(frame, _paper["paper"])
	var reach := side * 0.46
	var total := 0.0
	for cut in _cuts:
		total += float(cut["s"])
		_stroke(frame, place(float(cut["s"]), reach), Color(_paper["light"], 0.8), 2.0, 0.0)
	_stroke(frame, 0.0, _paper["thread"], 4.0, 0.0)
	if not _cuts.is_empty():
		var at := place(total / _cuts.size(), reach)
		var tip := frame.get_center() + (Vector2(side * 0.5 + 4.0, at) if _axis == "flat" else Vector2(at, side * 0.5 + 4.0))
		var out := Vector2.RIGHT if _axis == "flat" else Vector2.UP
		if _axis == "steep":
			tip = frame.get_center() + Vector2(at, -side * 0.5 + 14.0)
			out = Vector2.UP
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-9, -13), tip + Vector2(9, -13)]), P.WHITE)
		else:
			draw_colored_polygon(PackedVector2Array([tip, tip + out * 14.0 + Vector2(0, -9), tip + out * 14.0 + Vector2(0, 9)]), P.INK)


func _stroke(frame: Rect2, at: float, ink: Color, width: float, inset: float) -> void:
	var c := frame.get_center()
	var half := frame.size.x * 0.5 - inset
	if _axis == "flat":
		draw_line(Vector2(c.x - half, c.y + at), Vector2(c.x + half, c.y + at), ink, width, true)
	else:
		draw_line(Vector2(c.x + at, c.y - half), Vector2(c.x + at, c.y + half), ink, width, true)
