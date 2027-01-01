extends Control
## The small drawings in the "?" sheet, made of the same cards and marks as the game.

const Cards = preload("res://scripts/cards.gd")
const Palette = preload("res://scripts/palette.gd")
const DoorsView = preload("res://scripts/doors_view.gd")
const ToolButton_ = preload("res://scripts/tool_button.gd")

## Printed cards: suit (clubs, diamonds, hearts, spades) * 13 + rank from 2 to ace.
const ROWS := {
	"five_straight": [3, 17, 31, 45, 7], "five_flush": [27, 29, 32, 34, 37], "five_full": [7, 20, 33, 41, 2],
	"five_quads": [6, 19, 32, 45, 23], "five_royal": [44, 45, 46, 47, 48],
	"order_hk": [45, 32, 6, 19], "order_manila": [19, 32, 45, 6],
	"flush_hk": [1, 4, 6, 9, 12], "flush_manila": [14, 16, 17, 19, 21], "wheel": [12, 13, 27, 41, 3], "broadway": [9, 23, 37, 51, 0],
}

var kind := ""
var pal: Dictionary = {}
var num_font: Font


func _card(x: float, y: float, w: float, c: int, glow: bool = false) -> void:
	Cards.draw(self, Rect2(x, y, w, w * Cards.RATIO), c, num_font, Palette.GOLD if glow else Color.TRANSPARENT)


func _row(cards: Array) -> void:
	var w := 28.0
	var strip := (size.x - 2.0 - w) / maxf(1.0, cards.size() - 1.0)
	strip = minf(strip, w + 1.0)
	for i in cards.size():
		_card(1.0 + i * strip, (size.y - w * Cards.RATIO) / 2.0, w, cards[i])


func _wall(r: Rect2, seat: int) -> void:
	draw_rect(r, pal["walls"][seat])
	draw_rect(Rect2(r.position.x - 2.0, r.end.y - 4.0, r.size.x + 4.0, 4.0), pal["rail"])


func _draw() -> void:
	if ROWS.has(kind):
		_row(ROWS[kind])
		return
	match kind:
		"step_goal":
			for k in 4:
				Cards.back(self, Rect2(4 + k * 18, 12 + k * 3, 32, 50))
		"step_sets":
			_card(2, 18, 30, 21)
			_card(40, 18, 30, 33)
			_card(56, 18, 30, 46)
		"step_beat":
			_card(4, 30, 28, 17)
			_card(36, 20, 28, 48)
			_card(70, 8, 30, 39, true)
		"step_round":
			_wall(Rect2(14, 54, 76, 26), 1)
			_wall(Rect2(14, 28, 76, 26), 3)
			draw_rect(Rect2(10, 22, 84, 7), pal["concrete"])
			_flag(Vector2(78, 22), 20.0, 3)
		"storey":
			_wall(Rect2(4, 28, 52, 20), 2)
			_wall(Rect2(4, 6, 52, 22), 1)
			_card(18, 7, 11, 48, true)
			_card(33, 7, 11, 35, true)
		"flag":
			draw_rect(Rect2(6, 42, 48, 7), pal["concrete"])
			_flag(Vector2(40, 42), 36.0, 2)
		"door", "shutter":
			var r := Rect2(5, 5, 50, 42)
			draw_rect(r, pal["panel"])
			draw_rect(r, pal["main"] if kind == "door" else pal["guide"], false, 3.0 if kind == "door" else 1.5)
			if kind == "shutter":
				for k in 6:
					draw_line(Vector2(10, 11 + k * 6), Vector2(50, 11 + k * 6), pal["guide"], 2.0)
			else:
				draw_rect(Rect2(29, 9, 21, 33), Palette.TEAL)
				draw_string(num_font, Vector2(34, 32), "7", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color.WHITE)
		"bell":
			DoorsView.bell(self, size / 2.0, 17.0, Palette.GOLD, pal["ink"])
		_:
			ToolButton_.draw_kind(self, kind, size / 2.0, pal["ink"], Palette.GOLD, false)


func _flag(foot: Vector2, tall: float, seat: int) -> void:
	draw_line(foot, foot - Vector2(0, tall), pal["ink"], 2.0)
	var f := foot - Vector2(0, tall)
	var p := PackedVector2Array([f, f + Vector2(-24, 4), f + Vector2(-18, 9), f + Vector2(-24, 14), f + Vector2(0, 15)])
	draw_colored_polygon(p, pal["walls"][seat])
	p.append(p[0])
	draw_polyline(p, pal["ink"], 1.5, true)
