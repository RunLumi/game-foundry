extends Button
## A round header button with a drawn sign: the shore (a grid of trays), help or settings.

const P = preload("res://scripts/palette.gd")
const Ui = preload("res://scripts/ui.gd")

var sign := "help"


func _init(which: String = "help") -> void:
	sign = which
	custom_minimum_size = Vector2(Ui.TOUCH, Ui.TOUCH)
	Ui.dress(self, "plain")
	if which == "help":
		text = "?"
		add_theme_font_override("font", P.bold_font())
		add_theme_font_size_override("font_size", 24)


func _draw() -> void:
	var c := size / 2.0 + Vector2(0, -1)
	if sign == "shore":
		for dx in [-1, 1]:
			for dy in [-1, 1]:
				draw_rect(Rect2(c + Vector2(dx, dy) * 6.0 - Vector2(4, 4), Vector2(8, 8)), P.INK)
	elif sign == "settings":
		for i in 8:
			var out := Vector2.from_angle(TAU * i / 8.0)
			draw_line(c + out * 7.0, c + out * 11.5, P.INK, 4.0, true)
		draw_arc(c, 7.0, 0.0, TAU, 24, P.INK, 4.0, true)
