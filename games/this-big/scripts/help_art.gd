extends Control
## The small drawings in the "?" sheet, made of the same dice, mugs and fish as the game.

const Palette = preload("res://scripts/palette.gd")
const Art = preload("res://scripts/art.gd")
const ToolButton_ = preload("res://scripts/tool_button.gd")
const Look = preload("res://scripts/kit/skin.gd")

var kind := ""
var pal: Dictionary = {}
var font: Font = Look.font("res://fonts/SofiaSans-Variable.ttf", 800)


func _dice(values: Array, at: Vector2, w: float, face: int = 0) -> void:
	for i in values.size():
		var hit: bool = face > 0 and values[i] in [face, 1]
		Art.die(self, Rect2(at + Vector2(i * (w + 3.0), 0), Vector2(w, w)), values[i], true, pal["fish"] if hit else Color.TRANSPARENT)


func _fish(x: float, y: float, w: float, h: float, ghost: bool = false) -> void:
	Art.fish(self, Vector2(x, y), w, h, pal["fish"], pal["mark"] if ghost else pal["ink"], Palette.DIE, 1.0 if ghost else 0.0)


func _board(r: Rect2, marks: int, tint: int) -> void:
	draw_style_box(Look.box(pal["panel"], 4, pal["ink"], 2), r)
	var step := (r.size.x - 10.0) / marks
	if tint > 0:
		draw_rect(Rect2(r.position + Vector2(5, 3), Vector2(step * tint, r.size.y - 12.0)), pal["sea"])
	for k in marks + 1:
		draw_line(Vector2(r.position.x + 5.0 + k * step, r.end.y - 9.0), Vector2(r.position.x + 5.0 + k * step, r.end.y - 3.0), pal["ink"], 1.5)


func _draw() -> void:
	if pal.is_empty():
		return
	var c := size / 2.0
	var edge: Color = Palette.PIP
	match kind:
		"step_roll":
			_dice([2, 4, 4], Vector2(9, size.y - 30), 26)
			Art.mug(self, Rect2(14, 2, 74, 50), 0.0, edge)
		"step_claim":
			_board(Rect2(0, 8, size.x, 34), 10, 0)
			_fish(5, 22, 36, 18)
			_board(Rect2(0, 48, size.x, 36), 10, 0)
			_fish(5, 63, 62, 24)
		"step_doubt":
			Art.mug(self, Rect2(16, 0, 70, 44), 0.0, edge)
			_dice([1, 4, 6], Vector2(9, size.y - 30), 26, 4)
		"step_lose":
			_dice([3, 5, 5], Vector2(6, 14), 28)
			_dice([2], Vector2(38, 52), 28)
			draw_line(Vector2(34, 84), Vector2(72, 48), pal["mark"], 4.0, true)
		"fish":
			_board(Rect2(0, 5, size.x, 38), 8, 0)
			_fish(4, 20, 42, 20)
		"ghost":
			_fish(2, c.y, size.x - 6, 26, true)
		"likely":
			_board(Rect2(0, 5, size.x, 38), 8, 4)
		"wild":
			_dice([1], c - Vector2(18, 18), 36)
		"ring":
			_dice([4], c - Vector2(18, 18), 36, 4)
		"mug":
			Art.mug(self, Rect2(3, 3, 52, 40), 0.0, edge)
			draw_string(font, Vector2(23, 33), "5", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Palette.PIP)
		"hint", "log":
			ToolButton_.draw_kind(self, kind, c, pal["ink"], pal["fish"], true)
