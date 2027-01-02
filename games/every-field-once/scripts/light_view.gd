extends Button
## One of the three choices of light in the settings: a corner of land with its lane as it looks by day, by
## moonlight, or half and half when the device decides. Its name stands beside it.

const Palette = preload("res://scripts/palette.gd")

const HIGH := 60.0
const WIDE := 104.0  # of the picture

var look := "auto"
var chosen := false
var pal: Dictionary = {}


func _draw() -> void:
	if pal.is_empty():
		return
	var r := Rect2(Vector2(size.x - WIDE - 6.0 if is_layout_rtl() else 6.0, 6.0), Vector2(WIDE, size.y - 12.0))
	if look == "auto":
		_land(Rect2(r.position, Vector2(r.size.x * 0.5, r.size.y)), r, Palette.DAY)
		_land(Rect2(r.position + Vector2(r.size.x * 0.5, 0), Vector2(r.size.x * 0.5, r.size.y)), r, Palette.NIGHT)
	else:
		_land(r, r, Palette.DAY if look == "day" else Palette.NIGHT)
	if chosen:
		var at := r.position + Vector2(15, 15)
		draw_circle(at, 13.0, pal["ink"], true, -1.0, true)
		draw_polyline(PackedVector2Array([at + Vector2(-6, 0), at + Vector2(-2, 5), at + Vector2(6, -5)]), pal["panel"], 3.0, true)


## The part of the picture that lies in `part`, in the colours of one light.
func _land(part: Rect2, whole: Rect2, tones: Dictionary) -> void:
	draw_rect(part, tones["crop0"])
	var low := Rect2(Vector2(part.position.x, whole.position.y + whole.size.y * 0.55), Vector2(part.size.x, whole.size.y * 0.45))
	draw_rect(low, tones["crop1"])
	draw_line(low.position, low.position + Vector2(low.size.x, 0), tones["hedge"], 4.0)
	var disc := Vector2(whole.end.x - 14.0, whole.position.y + 13.0)
	if part.has_point(disc):
		draw_circle(disc, 7.0, tones["sun"] if tones == Palette.NIGHT else tones["crop4"], true, -1.0, true)
	for layer in [[tones["lane_edge"], 12.0], [tones["lane"], 8.0]]:
		var y := whole.position.y + whole.size.y * 0.78
		draw_line(Vector2(part.position.x, y), Vector2(part.end.x, y), layer[0], layer[1])
