extends Button
## The touch target over one token. A real Button (focus, keyboard, screen reader); the board
## draws the token and every mark, this only draws its focus ring and tells the board when
## it is pointed at.

signal pointed(on: bool)

var side := 0
var token := 0
var ring := Color.WHITE
var reach := 16.0
var aim := Vector2(22, 22)  # where the token is, inside this target


func _init() -> void:
	flat = true
	text = ""
	var none := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(k, none)
	mouse_entered.connect(func() -> void: pointed.emit(true))
	mouse_exited.connect(func() -> void: pointed.emit(false))


func _draw() -> void:
	if has_focus(true):
		draw_arc(aim, reach, 0.0, TAU, 48, ring, 3.0, true)
		draw_arc(aim, reach + 3.0, 0.0, TAU, 48, Color(0, 0, 0, 0.55), 1.5, true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
		pointed.emit(what == NOTIFICATION_FOCUS_ENTER)
		queue_redraw()
