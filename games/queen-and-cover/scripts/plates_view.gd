extends Control
## Who plays: one plate each with a portrait, the name, the pieces still on the board and the points of the match.
## On tall screens the counter of the cafe is behind them.

const BoardView = preload("res://scripts/board_view.gd")
const Palette = preload("res://scripts/palette.gd")
const FACES := preload("res://assets/regulars.jpg")
const CAFE := preload("res://assets/cafe.jpg")
const PLATE := 62.0

var pal: Dictionary = {}
var font: Font
var num_font: Font
var px := 17
## {"name", "face": 0..2 or -1, "cream": bool, "left": pieces on the board, "of": 9 or 18, "queen": has covered her, "points": String, "turn": bool}
var plates: Array = []


func _init() -> void:
	clip_contents = true


func plate_rect(i: int) -> Rect2:
	var n := maxi(1, plates.size())
	var w := (size.x - 20.0 - 8.0 * (n - 1)) / n
	return Rect2(10.0 + i * (w + 8.0), size.y - PLATE - 3.0, w, PLATE)


func face_rect(i: int) -> Rect2:
	var r := plate_rect(i)
	return Rect2(r.position + Vector2(6, 7), Vector2(48, 48))


## What is left for a name beside the portrait and the points.
func text_room(i: int) -> float:
	return plate_rect(i).size.x - 62.0 - 6.0 - (num_font.get_string_size(plates[i]["points"], HORIZONTAL_ALIGNMENT_LEFT, -1, px + 3).x + 6.0 if plates[i]["points"] != "" else 0.0)


func _draw() -> void:
	if pal.is_empty() or size.x < 60.0:
		return
	if size.y > PLATE + 26.0:
		_cafe()
	for i in plates.size():
		_plate(i)


func _cafe() -> void:
	# The picture covers the strip and keeps its shape; what is too much goes at the sides or above and below.
	var t := CAFE.get_size()
	var k := maxf(size.x / t.x, size.y / t.y)
	var cut := size / k
	draw_texture_rect_region(CAFE, Rect2(Vector2.ZERO, size), Rect2(Vector2((t.x - cut.x) * 0.42, clampf(t.y * 0.56 - cut.y * 0.5, 0.0, t.y - cut.y)), cut), pal["cafe"])


func _plate(i: int) -> void:
	var p: Dictionary = plates[i]
	var r := plate_rect(i)
	draw_style_box(_box(pal["panel"], pal["main"] if p["turn"] else pal["guide"], 3 if p["turn"] else 1), r)
	var f := face_rect(i)
	if p["face"] >= 0:
		var s := FACES.get_size().y
		draw_texture_rect_region(FACES, f, Rect2(p["face"] * s, 0, s, s))
		draw_rect(f, pal["main"], false, 1.5)
	else:
		BoardView.disc(self, f.get_center(), 21.0, "cream" if p["cream"] else "black")
	var x := f.end.x + 8.0
	var size_ := px
	while size_ > 16 and font.get_string_size(p["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x > text_room(i):
		size_ -= 1
	draw_string(font, Vector2(x, r.position.y + 25.0), p["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, size_, pal["ink"])
	if p["points"] != "":
		var w := num_font.get_string_size(p["points"], HORIZONTAL_ALIGNMENT_LEFT, -1, px + 3).x
		draw_string(num_font, Vector2(r.end.x - w - 8.0, r.position.y + 26.0), p["points"], HORIZONTAL_ALIGNMENT_LEFT, -1, px + 3, pal["main"])
	_pieces(p, Vector2(x, r.position.y + 44.0), r.end.x - 7.0 - x)
	if p["turn"]:  # not by colour alone
		var a := Vector2(r.get_center().x, r.end.y)
		draw_colored_polygon(PackedVector2Array([a + Vector2(-8, -1), a + Vector2(8, -1), a + Vector2(0, 7)]), pal["main"])


## A small disc for each piece still on the board, a dot for each that is down, and the queen for who has her.
func _pieces(p: Dictionary, at: Vector2, room: float) -> void:
	var n: int = mini(9, p["of"])
	var step := minf(14.0, (room - 16.0) / n)
	var r := minf(6.0, step * 0.5)
	for k in n:
		var c := at + Vector2(r + k * step, 0)
		if p["of"] > 9:  # alone: a disc stands for two pieces
			if k * 2 < p["left"]:
				BoardView.disc(self, c, r, "cream" if k % 2 == 0 else "black")
			else:
				draw_circle(c, 1.8, pal["guide"], true, -1.0, true)
		elif k < p["left"]:
			BoardView.disc(self, c, r, "cream" if p["cream"] else "black")
		else:
			draw_circle(c, 1.8, pal["guide"], true, -1.0, true)
	if p["queen"]:
		BoardView.disc(self, at + Vector2(r * 2.0 + n * step, 0), 7.5, "queen")


static func _box(fill: Color, edge: Color, wide: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(wide)
	s.set_corner_radius_all(12)
	return s
