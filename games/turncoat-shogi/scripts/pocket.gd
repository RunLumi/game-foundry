extends Control
## One pocket: a row on the panel with a dashed stitched seam along its top edge. It shows each
## type a side holds as a coat with its count, and each is a real button of at least 44 px. Empty,
## it shows only the seam and the owner's name. Drawing reads the host; nothing here changes state.

const R = preload("res://scripts/rules.gd")
const PieceArt = preload("res://scripts/piece_art.gd")

signal picked(type: int)

const ROW_H := 52.0
const SLOT := 48.0  # seven types fit in 347 px
const RADIUS := 14.0  # the panel corners
const LEFT := 6.0
const COAT_W := 34.0
const KIND := ["", "pawn", "lance", "knight", "silver", "gold", "bishop", "rook", "king"]
const BADGE_R := 11.0
const SLOTS := 7

var host = null
var side := 0
var who_name := ""
var _types: Array = []
var _buttons: Array = []
var _name: Label = null


## `owner_name` is the name shown when the pocket is empty; defaults to "You" or "Them".
func setup(h, s: int, owner_name := "") -> void:
	host = h
	side = s
	who_name = owner_name
	custom_minimum_size = Vector2(0, ROW_H)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	_name = Label.new()
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name.add_theme_font_size_override("font_size", 16)
	if "f_ui" in host and host.f_ui != null:
		_name.add_theme_font_override("font", host.f_ui)
	_name.add_theme_color_override("font_color", host.pal["soft"])
	add_child(_name)
	for i in SLOTS:
		var b := Button.new()
		b.flat = true
		b.text = ""
		b.focus_mode = Control.FOCUS_ALL
		var none := StyleBoxEmpty.new()
		for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			b.add_theme_stylebox_override(k, none)
		b.pressed.connect(_on_slot.bind(i))
		add_child(b)
		_buttons.append(b)
	resized.connect(_layout)
	refresh()


## The types this side holds, and the buttons for them.
func refresh() -> void:
	if host == null:
		return
	var hands: Array = host.st["hands"][side]
	_types = []
	for t in range(1, 8):
		if int(hands[t]) > 0:
			_types.append(t)
	for i in SLOTS:
		var b: Button = _buttons[i]
		b.visible = i < _types.size()
		if b.visible:
			var t: int = _types[i]
			b.accessibility_name = tr("%d %s in %s pocket") % [int(hands[t]), tr(KIND[t]), _who()]
	_name.visible = _types.is_empty()
	_name.text = who_name if who_name != "" else (tr("You") if side == int(host.my_side()) else tr("Them"))
	_layout()
	queue_redraw()


func _who() -> String:
	return tr("your") if side == int(host.my_side()) else tr("their")


func _on_slot(i: int) -> void:
	if i < _types.size():
		picked.emit(int(_types[i]))


func _layout() -> void:
	for i in SLOTS:
		var b: Button = _buttons[i]
		b.position = Vector2(LEFT + i * SLOT, 3.0)
		b.size = Vector2(SLOT - 2.0, ROW_H - 6.0)
	_name.position = Vector2(12.0, ROW_H / 2.0 - 11.0)
	_name.size = Vector2(maxf(size.x - 24.0, 0.0), 24.0)


func _draw() -> void:
	if host == null:
		return
	var panel := StyleBoxFlat.new()
	panel.bg_color = host.pal["panel"]
	panel.set_corner_radius_all(RADIUS)
	draw_style_box(panel, Rect2(Vector2.ZERO, size))
	_seam()
	var hands: Array = host.st["hands"][side]
	var mine: bool = side == int(host.my_side())
	for i in _types.size():
		var t: int = _types[i]
		var c := Vector2(LEFT + i * SLOT + SLOT / 2.0, ROW_H / 2.0 + 1.0)
		var lift := 1.0 if (mine and int(host.sel) == 81 + t) else 0.0
		PieceArt.paint(self, host.pal, t | (side << 4), c, COAT_W, host.face, host.stitches, {"lift": lift, "font": host.f_num})
		var count := int(hands[t])
		if count > 1:
			# Inside its own slot: right edge of the slot, below the seam.
			_badge(Vector2(LEFT + i * SLOT + SLOT - BADGE_R - 1.0, BADGE_R + 6.0), count)


## A stitched seam just inside the top edge: a dashed line with its ends inside the rounded corners.
func _seam() -> void:
	var col: Color = host.pal["guide"]
	draw_dashed_line(Vector2(RADIUS, 3.5), Vector2(size.x - RADIUS, 3.5), col, 1.5, 5.0, true, true)


func _badge(c: Vector2, count: int) -> void:
	var f: Font = host.f_ui if ("f_ui" in host and host.f_ui != null) else ThemeDB.fallback_font
	draw_circle(c, BADGE_R, host.pal["ink"])
	draw_string(f, Vector2(c.x - BADGE_R, c.y + 6.0), str(count), HORIZONTAL_ALIGNMENT_CENTER, BADGE_R * 2.0, 16, host.pal["ground"])
