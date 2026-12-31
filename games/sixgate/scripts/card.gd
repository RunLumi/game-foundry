extends Button
## One choice in the tray under the board: the token, an arrow, and the badge for what the
## move does. A large target for a small token; tapping it is the same as tapping the token.

const Board = preload("res://scripts/board.gd")

signal pointed(on: bool)

var side := 0
var token := 0
var kind := "move"
var steps := 0
var hinted := false
var tag := 0  # 1, 2, 3 when there are several choices: the same number is on the token
var font: Font
var pal: Dictionary = {}


func _init() -> void:
	text = ""
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(52, 60)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_entered.connect(func() -> void: pointed.emit(true))
	mouse_exited.connect(func() -> void: pointed.emit(false))


func _draw() -> void:
	if pal.is_empty():
		return
	var mid := size / 2.0
	var r := minf(size.y * 0.3, size.x * 0.2)
	var gap := minf(size.x * 0.27, r * 1.9)
	Board.paint_token(self, mid - Vector2(gap, 0), r, side, pal)
	var a := mid - Vector2(gap - r - 3.0, 0)
	var b := mid + Vector2(gap - r - 4.0, 0)
	if b.x > a.x + 4.0:
		draw_line(a, b, pal["ink"], 2.5, true)
		draw_polyline(PackedVector2Array([b + Vector2(-5, -5), b, b + Vector2(-5, 5)]), pal["ink"], 2.5, true)
	Board.paint_badge(self, mid + Vector2(gap, 0), r * 0.92, kind, pal)
	if hinted:
		Board.dashed_ring(self, mid - Vector2(gap, 0), r + 5.0, pal["hint"], 3.0)
	if tag > 0 and font != null:
		Board.paint_tag(self, mid - Vector2(gap, 0) + Vector2(-r, r) * 0.78, 10.0, tag, font, pal)


func _notification(what: int) -> void:
	if what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
		pointed.emit(what == NOTIFICATION_FOCUS_ENTER)
