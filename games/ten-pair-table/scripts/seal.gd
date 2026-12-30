extends Control
## Milestone seal: a ceramic tile, a rounded square (corners about 22% of the diameter) with a
## 45 degree notch cut from the top-right corner, an edge outline, a thin inner ring from 48 px,
## and the mark number. It scales in once (0.6 to 1.0) unless reduced motion is on, and always
## ends at exactly scale 1.0.

## Disc, edge and number. The edge colour on the disc is about 3.5:1, so the number uses a
## dark green-black ink (about 8:1 on the disc).
const DISC := Color("#8DB39A")
const EDGE := Color("#2B2623")
const NUMBER := Color("#1B261F")

const CORNER := 0.22  ## corner radius as a share of the diameter
const NOTCH := 0.16  ## notch leg length as a share of the diameter
const RING_INSET := 6.0  ## inner ring distance from the outline, in px

var mark := 1
var dia := 72.0
var font: Font = null


func setup(m: int, px: float, f: Font, animate: bool, a11y: String) -> void:
	mark = m
	dia = px
	font = f
	custom_minimum_size = Vector2(px, px)
	size = Vector2(px, px)
	pivot_offset = Vector2(px, px) * 0.5
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	accessibility_name = a11y
	add_to_group("seal")
	if animate:
		scale = Vector2(0.6, 0.6)
		_animate_in.call_deferred()


func _animate_in() -> void:
	if not is_inside_tree():
		scale = Vector2.ONE
		return
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Closed tile outline inset by a distance from the bounds: rounded corners on three sides,
## a 45 degree chamfer on the top-right.
func _tile_points(inset: float) -> PackedVector2Array:
	var x0 := inset
	var y0 := inset
	var x1 := dia - inset
	var y1 := dia - inset
	var rr := maxf(1.0, CORNER * dia - inset)
	var n := NOTCH * dia
	var pts := PackedVector2Array()
	# top edge, then the notch down to the right edge
	pts.append(Vector2(x0 + rr, y0))
	pts.append(Vector2(x1 - n, y0))
	pts.append(Vector2(x1, y0 + n))
	# bottom-right corner
	_arc(pts, Vector2(x1 - rr, y1 - rr), rr, 0.0, PI * 0.5)
	# bottom-left corner
	_arc(pts, Vector2(x0 + rr, y1 - rr), rr, PI * 0.5, PI)
	# top-left corner
	_arc(pts, Vector2(x0 + rr, y0 + rr), rr, PI, PI * 1.5)
	return pts


func _arc(pts: PackedVector2Array, center: Vector2, r: float, a0: float, a1: float) -> void:
	var steps := 12
	for i in range(steps + 1):
		var a := lerpf(a0, a1, float(i) / float(steps))
		pts.append(center + Vector2(cos(a), sin(a)) * r)


func _draw() -> void:
	var c := Vector2(dia, dia) * 0.5
	var outline := _tile_points(1.0)
	draw_colored_polygon(outline, DISC)
	var closed := outline.duplicate()
	closed.append(outline[0])
	draw_polyline(closed, EDGE, 2.0, true)
	if dia >= 48.0:
		var ring := _tile_points(RING_INSET)
		ring.append(ring[0])
		draw_polyline(ring, Color(EDGE, 0.7), 1.0, true)
	if font != null:
		var txt := str(mark)
		var fs := 16 if dia < 48.0 else (20 if txt.length() >= 3 else 26)
		draw_string(font, Vector2(0.0, c.y + fs * 0.35), txt, HORIZONTAL_ALIGNMENT_CENTER, dia, fs, NUMBER)
