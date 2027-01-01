extends Control
## The small drawings in the "?" sheet, made of the same discs, powder and lines as the game.

const BoardView = preload("res://scripts/board_view.gd")
const Palette = preload("res://scripts/palette.gd")
const ToolButton_ = preload("res://scripts/tool_button.gd")

var kind := ""
var pal: Dictionary = {}


func _init() -> void:
	clip_contents = true


func _wood() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.WOOD.lightened(0.18))
	draw_rect(Rect2(Vector2.ZERO, size), pal["main"] if pal["ground"].get_luminance() > 0.5 else Palette.DAY["main"], false, 3.0)


func _hole(at: Vector2, r: float = 15.0) -> void:
	draw_circle(at, r, Palette.HOLE, true, -1.0, true)


func _track(a: Vector2, b: Vector2) -> void:
	draw_line(a, b, Color(0.45, 0.24, 0.10, 0.25), 10.0, true)
	draw_line(a, b, Color.WHITE, 6.0, true)


func _aim(a: Vector2, b: Vector2) -> void:
	draw_line(a, b, Color(1, 1, 1, 0.8), 5.0, true)
	draw_dashed_line(a, b, Palette.LINE, 2.5, 6.0, true, true)


func _arrow(a: Vector2, b: Vector2, tint: Color) -> void:
	draw_line(a, b, tint, 3.0, true)
	var w := (b - a).normalized()
	draw_colored_polygon(PackedVector2Array([b + w * 7.0, b + w.orthogonal() * 5.5, b - w.orthogonal() * 5.5]), tint)


## A curved arrow back to the board.
func _returns(at: Vector2) -> void:
	draw_arc(at, 11.0, -PI * 0.7, PI * 0.6, 24, Palette.LINE, 3.0, true)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-13, -6), at + Vector2(-2, -12), at + Vector2(-4, 1)]), Palette.LINE)


func _draw() -> void:
	match kind:
		"hint", "back", "score":
			ToolButton_.draw_kind(self, kind, size / 2.0, pal["ink"], Palette.GOLD, false)
			return
		"plate":
			for k in 2:
				draw_rect(Rect2(3 + k * 31, 12, 27, 30), pal["panel"])
				draw_rect(Rect2(3 + k * 31, 12, 27, 30), pal["main"] if k == 1 else pal["guide"], false, 3.5 if k == 1 else 1.5)
				for j in 3:
					BoardView.disc(self, Vector2(10 + k * 31 + j * 7, 27), 3.5, "black" if k == 0 else "cream")
			return
	_wood()
	var w := size.x
	var h := size.y
	match kind:
		"step_slide":
			for y in [h * 0.38, h * 0.74]:
				draw_line(Vector2(12, y), Vector2(w - 12, y), Palette.BLACK, 1.5)
			BoardView.disc(self, Vector2(w * 0.5, h * 0.56), 14.0, "striker")
			_arrow(Vector2(w * 0.5 + 19, h * 0.56), Vector2(w - 17, h * 0.56), Palette.LINE)
			_arrow(Vector2(w * 0.5 - 19, h * 0.56), Vector2(17, h * 0.56), Palette.LINE)
		"step_aim":
			_hole(Vector2(w - 12, 12))
			_aim(Vector2(26, h - 18), Vector2(53, 42))
			BoardView.disc(self, Vector2(26, h - 18), 13.0, "striker")
			draw_arc(Vector2(53, 42), 12.0, 0.0, TAU, 28, Palette.LINE, 2.0, true)
			BoardView.disc(self, Vector2(70, 29), 10.0, "cream")
		"step_shoot":
			draw_colored_polygon(PackedVector2Array([Vector2(14, h * 0.62), Vector2(w - 14, h * 0.30), Vector2(w - 14, h * 0.62)]), Color(Palette.BLACK, 0.22))
			draw_colored_polygon(PackedVector2Array([Vector2(14, h * 0.62), Vector2(w * 0.66, h * 0.405), Vector2(w * 0.66, h * 0.62)]), Palette.DAY["main"])
			draw_circle(Vector2(w * 0.66, h * 0.55), 11.0, Palette.BLACK, true, -1.0, true)
			draw_circle(Vector2(w * 0.66, h * 0.55), 8.5, Palette.CREAM, true, -1.0, true)
		"step_goal":
			_hole(Vector2(w - 16, 18), 19.0)
			_track(Vector2(16, h - 14), Vector2(w - 34, 32))
			BoardView.disc(self, Vector2(w - 30, 29), 11.0, "cream")
			BoardView.disc(self, Vector2(26, 24), 10.0, "black")
		"queen_free":
			_hole(Vector2(w - 14, 14), 17.0)
			BoardView.disc(self, Vector2(w - 14, 15), 8.0, "cream")
			BoardView.disc(self, Vector2(w * 0.42, h * 0.58), 13.0, "queen")
			_arrow(Vector2(w * 0.42 + 15, h * 0.58 - 9), Vector2(w - 36, 29), Palette.LINE)
		"queen_cover":
			_hole(Vector2(w - 14, 14), 17.0)
			BoardView.disc(self, Vector2(w - 14, 15), 8.0, "queen")
			_track(Vector2(14, h - 12), Vector2(w - 40, 32))
			BoardView.disc(self, Vector2(w - 38, 31), 11.0, "cream")
		"queen_last":
			_hole(Vector2(15, 14), 17.0)
			BoardView.disc(self, Vector2(w - 24, h * 0.5), 12.0, "queen")
			_returns(Vector2(36, h * 0.64))
			BoardView.disc(self, Vector2(60, h * 0.64), 11.0, "cream")
		"foul":
			_hole(Vector2(16, 15), 19.0)
			BoardView.disc(self, Vector2(18, 18), 12.0, "striker", 0.85)
			_returns(Vector2(48, h * 0.66))
			BoardView.disc(self, Vector2(w - 17, h * 0.66), 11.0, "cream")
			BoardView.disc(self, Vector2(w - 36, h * 0.66), 11.0, "cream")
		"other":
			_hole(Vector2(w - 16, 16), 19.0)
			_track(Vector2(14, h - 14), Vector2(w - 36, 32))
			BoardView.disc(self, Vector2(w - 30, 28), 11.0, "black")
		"ghost":
			_aim(Vector2(9, h - 8), Vector2(25, 31))
			draw_arc(Vector2(25, 31), 10.0, 0.0, TAU, 28, Palette.LINE, 2.0, true)
			BoardView.disc(self, Vector2(38, 21), 8.0, "cream")
			_arrow(Vector2(44, 16), Vector2(53, 9), Palette.LINE)
		"track":
			_track(Vector2(8, h - 10), Vector2(w - 18, 16))
			BoardView.disc(self, Vector2(w - 17, 16), 8.5, "cream")
