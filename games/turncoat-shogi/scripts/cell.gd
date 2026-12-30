extends Button
## One square of the board. A real Button (focus, keyboard, spoken name) with no look of its own:
## board_art.gd draws the square, the coat and every mark. This draws only its focus ring.

var point := -1
var ring := Color.WHITE
var reach := 18.0


func _init() -> void:
	flat = true
	text = ""
	focus_mode = Control.FOCUS_ALL
	var none := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(k, none)


func _draw() -> void:
	if has_focus(true):
		draw_arc(size / 2.0, reach, 0.0, TAU, 40, ring, 3.0, true)
		draw_arc(size / 2.0, reach + 3.0, 0.0, TAU, 40, Color(0, 0, 0, 0.55), 1.5, true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
		queue_redraw()
