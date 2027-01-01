extends Control
## The three neighbours: name, what they just did, and how many cards they hold, always in sight. The one on turn has
## a lit door; who has passed has the shutter down; the last card rings a bell.

const Cards = preload("res://scripts/cards.gd")
const Palette = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")

const SIDE := 10.0
const GAP := 8.0

var pal: Dictionary = {}
var name_font: Font
var num_font: Font
var px := 17
var doors: Array = []  # {"seat", "name", "line", "count", "turn", "out"}


func height_for() -> float:
	return ceilf(name_font.get_height(px)) * 2.0 + 12.0


func door_rect(i: int) -> Rect2:
	var w := (size.x - 2.0 * SIDE - 2.0 * GAP) / 3.0
	return Rect2(SIDE + i * (w + GAP), 2.0, w, size.y - 4.0)


## The room for the words, beside the number of cards.
func text_room(i: int) -> float:
	return door_rect(i).size.x - 44.0


func _draw() -> void:
	for i in doors.size():
		_door(door_rect(i), doors[i], i)


func _door(r: Rect2, d: Dictionary, i: int) -> void:
	var fill: Color = pal["panel"]
	var s := Look.box(fill, 5, pal["main"] if d["turn"] else pal["guide"], 3 if d["turn"] else 1, Color(0, 0, 0, 0), 0, Vector2.ZERO)
	draw_style_box(s, r)
	draw_rect(Rect2(r.position.x + 3.0, r.position.y + 6.0, 5.0, r.size.y - 12.0), pal["walls"][d["seat"]])
	if d["out"]:
		for k in int((r.size.y - 8.0) / 6.0):
			var y := r.position.y + 7.0 + k * 6.0
			draw_line(Vector2(r.end.x - 31.0, y), Vector2(r.end.x - 6.0, y), Color(pal["guide"], 0.7), 1.5)
	var ink: Color = pal["ink"]
	var line := name_font.get_height(px)
	var x := r.position.x + 12.0
	var y0 := r.get_center().y - line
	draw_string(name_font, Vector2(x, y0 + name_font.get_ascent(px)), d["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
	var p := px
	while p > 16 and name_font.get_string_size(d["line"], HORIZONTAL_ALIGNMENT_LEFT, -1, p).x > text_room(i):
		p -= 1
	draw_string(name_font, Vector2(x, y0 + line + name_font.get_ascent(p)), d["line"], HORIZONTAL_ALIGNMENT_LEFT, -1, p, pal["soft"])
	# The cards held: a number on a card back; the last one is red, with a bell.
	var c := Rect2(r.end.x - 32.0, r.get_center().y - 20.0, 26.0, 40.0)
	var last: bool = d["count"] == 1
	draw_style_box(Look.box(pal["main"] if last else Palette.TEAL, 4, Palette.CARD, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO), c)
	var text := str(d["count"])
	var n := 19
	var w := num_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
	draw_string(num_font, Vector2(c.get_center().x - w / 2.0, c.get_center().y + 7.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, n, pal["on_main"] if last else Color.WHITE)
	if last:
		bell(self, Vector2(c.position.x, c.position.y + 2.0), 8.0, Palette.GOLD, Palette.NAVY)


static func bell(ci: CanvasItem, at: Vector2, r: float, fill: Color, ink: Color) -> void:
	var p := PackedVector2Array([at + Vector2(-0.95, 0.55) * r, at + Vector2(-0.6, 0.2) * r, at + Vector2(-0.55, -0.45) * r, at + Vector2(0, -0.95) * r,
		at + Vector2(0.55, -0.45) * r, at + Vector2(0.6, 0.2) * r, at + Vector2(0.95, 0.55) * r])
	ci.draw_colored_polygon(p, fill)
	p.append(p[0])
	ci.draw_polyline(p, ink, maxf(1.0, r * 0.16), true)
	ci.draw_circle(at + Vector2(0, 0.8) * r, r * 0.22, ink, true, -1.0, true)
