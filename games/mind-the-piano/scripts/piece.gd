extends Button
## One piece of furniture: drawn by furniture.gd, tapped like a button, or dragged. It reports what
## the finger does; board.gd decides where it may go.

signal grabbed(piece)
signal dragged(piece, at)
signal released(piece, kept)  # kept is false when the system took the touch away

const Furniture = preload("res://scripts/furniture.gd")
const R = preload("res://scripts/rules.gd")
const SLOP := 9.0  # a finger may wander this far and still be tapping

var index := 0
var kind := 0
var variant := 0
var unit := 60.0
var lift := 0.0:
	set(v):
		lift = v
		queue_redraw()
var picked := false:
	set(v):
		picked = v
		queue_redraw()
var hinted := false:
	set(v):
		hinted = v
		queue_redraw()
var mark := Color.BLACK
var halo := Color.WHITE
var _press := Vector2.INF
var _dragging := false
var _moved := false


func _init() -> void:
	flat = true
	text = ""
	action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(k, StyleBoxEmpty.new())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func fit(u: float) -> void:
	unit = u
	var box := Vector2.ZERO
	for c in R.CELLS[kind]:
		box = box.max(Vector2(c) + Vector2.ONE)
	size = box * u
	queue_redraw()


## Only the squares the piece really covers can be touched.
func _has_point(p: Vector2) -> bool:
	return R.CELLS[kind].any(func(c: Vector2i) -> bool: return Rect2(Vector2(c) * unit, Vector2.ONE * unit).has_point(p))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_press = get_global_transform() * e.position
			_dragging = false
		elif _dragging:
			_dragging = false
			_moved = true  # the button's own "pressed" follows this event; it was not a tap
			set_deferred("_moved", false)
			released.emit(self, not e.canceled)
	elif e is InputEventMouseMotion and _press.is_finite() and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		var at: Vector2 = get_global_transform() * e.position
		if not _dragging and at.distance_to(_press) > SLOP:
			_dragging = true
			grabbed.emit(self)
		if _dragging:
			dragged.emit(self, at - _press)


## True while a drag is under way, and for the press that ends one: that is not a tap.
func was_dragged() -> bool:
	return _dragging or _moved


func _draw() -> void:
	Furniture.paint(self, kind, variant, Vector2.ZERO, unit, lift)
	if picked or hinted or has_focus(true):
		var cells: Array = R.CELLS[kind]
		for c in cells:
			for side in [[Vector2i(0, -1), Vector2(0, 0), Vector2(1, 0)], [Vector2i(1, 0), Vector2(1, 0), Vector2(1, 1)], [Vector2i(0, 1), Vector2(1, 1), Vector2(0, 1)], [Vector2i(-1, 0), Vector2(0, 1), Vector2(0, 0)]]:
				if cells.has(c + side[0]):
					continue
				var a: Vector2 = (Vector2(c) + side[1]) * unit
				var z: Vector2 = (Vector2(c) + side[2]) * unit
				var inward := -Vector2(side[0]) * unit * 0.03
				draw_line(a + inward, z + inward, halo, maxf(4.5, unit * 0.085), true)
				if hinted and not picked:
					draw_dashed_line(a + inward, z + inward, mark, maxf(2.5, unit * 0.045), unit * 0.11, true, true)
				else:
					draw_line(a + inward, z + inward, mark, maxf(2.5, unit * 0.045), true)
