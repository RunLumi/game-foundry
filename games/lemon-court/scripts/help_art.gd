extends Control
## The small drawings in the "?" sheet, made of the same tiles and marks as the game.

const Tiles = preload("res://scripts/tiles.gd")
const TileArt = preload("res://scripts/tile_art.gd")
const ToolButton_ = preload("res://scripts/tool_button.gd")
const Look = preload("res://scripts/kit/skin.gd")

var kind := ""
var pal: Dictionary = {}
var font: Font = Look.font("res://fonts/SofiaSans-Variable.ttf", 800)


func _row(ids: Array, at: Vector2, w: float, ring: Color = Color.TRANSPARENT) -> void:
	for i in ids.size():
		TileArt.draw(self, Rect2(at + Vector2(i * (w + 1.0), 0), Vector2(w, w * 1.25)), ids[i], font, ring)


func _arrow(a: Vector2, b: Vector2) -> void:
	draw_line(a, b, pal["mark"], 3.0, true)
	var way := (b - a).normalized()
	for turn in [2.6, -2.6]:
		draw_line(b, b + way.rotated(turn) * 9.0, pal["mark"], 3.0, true)


func _draw() -> void:
	if pal.is_empty():
		return
	var c := size / 2.0
	match kind:
		"step_groups":
			_row([Tiles.make(0, 8), Tiles.make(1, 8), Tiles.make(3, 8)], Vector2(8, 2), 28)
			_row([Tiles.make(2, 4), Tiles.make(2, 5), Tiles.make(2, 6)], Vector2(8, 46), 28)
		"step_place":
			_row([Tiles.make(1, 9), Tiles.make(1, 10)], Vector2(4, 2), 26)
			_row([Tiles.make(1, 11)], Vector2(66, 50), 28, pal["mark"])
			_arrow(Vector2(80, 46), Vector2(74, 26))
		"step_borrow":
			_row([Tiles.make(0, 3), Tiles.make(0, 4), Tiles.make(0, 5), Tiles.make(0, 6)], Vector2(2, 2), 24)
			_arrow(Vector2(88, 36), Vector2(76, 50))
			_row([Tiles.make(0, 6), Tiles.make(1, 6), Tiles.make(2, 6)], Vector2(14, 54), 24)
		"step_out":
			draw_style_box(Look.box(pal["panel"], 10, pal["guide"], 2), Rect2(6, 20, size.x - 12, 48))
			draw_polyline(PackedVector2Array([c + Vector2(-14, 0), c + Vector2(-4, 10), c + Vector2(16, -12)]), pal["main"], 5.0, true)
		"marks":
			draw_style_box(Look.box(Color("#FFF8E7"), 8), Rect2(0, c.y - 23, size.x, 46))
			for i in 4:
				TileArt.mark(self, i, Vector2(size.x * (0.27 if i % 2 == 0 else 0.73), c.y + (-11 if i < 2 else 11)), 18.0, TileArt.ink(i))
		"lemon":
			TileArt.draw(self, Rect2(c - Vector2(18, 23), Vector2(36, 46)), Tiles.LEMON, font, Color.TRANSPARENT, [1, 7])
		"fresh":
			TileArt.draw(self, Rect2(c - Vector2(16, 20), Vector2(32, 40)), Tiles.make(3, 5), font, pal["lemon"])
		"bad":
			var r := Rect2(c - Vector2(27, 19), Vector2(54, 38))
			_row([Tiles.make(2, 1), Tiles.make(2, 2)], r.position + Vector2(5, 4), 21)
			for side in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end], [r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]:
				draw_dashed_line(side[0], side[1], pal["mark"], 2.5, 6.0)
		"chip":
			draw_texture_rect(load("res://assets/hen.png"), Rect2(c - Vector2(21, 21), Vector2(42, 42)), false)
			draw_arc(c, 22.0, 0, TAU, 48, pal["mark"], 3.5, true)
		"sort", "undo", "hint":
			ToolButton_.draw_kind(self, kind, c, pal["ink"], pal["lemon"], true, true, font)
