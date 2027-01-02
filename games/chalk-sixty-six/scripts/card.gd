extends Button
## One playing card on the table: a real Button (focus, keyboard, screen reader) that draws its
## face or its back with deck_art.gd. A tap reports `tapped`; a short drag upwards reports
## `flicked` (the player throws the card on the table); a drag in any direction reports
## `dropped` with the point of release, which is how the trump card is pulled over the talon.
const DeckArt = preload("res://scripts/deck_art.gd")
const Chalk = preload("res://scripts/chalk.gd")
const I18n = preload("res://scripts/i18n.gd")

signal tapped(card: int)
signal flicked(card: int)
signal dropped(card: int, at: Vector2)

#i18n>
## By card number: suit * 5 + rank.
const NAMES := [
	"Jack of hearts", "Queen of hearts", "King of hearts", "Ten of hearts", "Ace of hearts",
	"Jack of diamonds", "Queen of diamonds", "King of diamonds", "Ten of diamonds", "Ace of diamonds",
	"Jack of spades", "Queen of spades", "King of spades", "Ten of spades", "Ace of spades",
	"Jack of clubs", "Queen of clubs", "King of clubs", "Ten of clubs", "Ace of clubs",
]
const HIDDEN_NAME := "Face-down card"
#<i18n
const FLICK := 26.0

var card := 0
var face_up := true:
	set(v):
		if face_up != v:
			face_up = v
			_rename()
			queue_redraw()
var lifted := false:
	set(v):
		if lifted != v:
			lifted = v
			queue_redraw()
var dim := false:
	set(v):
		if dim != v:
			dim = v
			queue_redraw()
var marked := false:   ## the hint's card: a brass ring, never colour alone (the card also rises)
	set(v):
		if marked != v:
			marked = v
			queue_redraw()
var four_colour := false:
	set(v):
		if four_colour != v:
			four_colour = v
			queue_redraw()
## What the table wants said for this card where it lies ("Trump card: ace of hearts",
## "Queen of clubs, trump, lifted"). Only ever set for a card that lies face up.
var spoken := "":
	set(v):
		if spoken != v:
			spoken = v
			_rename()
## Free dragging (the trump card); otherwise only the upward flick is followed.
var draggable := false
var _press_at := Vector2.ZERO
var _home := Vector2.ZERO
var _held := false
var _moved := false


func setup(id: int, up: bool = true) -> void:
	card = id
	face_up = up
	text = ""
	flat = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(44, 62)
	var none := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(k, none)
	add_theme_font_size_override("font_size", 16)
	_rename()
	if not pressed.is_connected(_on_pressed):
		pressed.connect(_on_pressed)


static func name_of(id: int) -> String:
	return I18n.t(NAMES[id])


func _rename() -> void:
	if not face_up:
		accessibility_name = I18n.t(HIDDEN_NAME)
	else:
		accessibility_name = spoken if spoken != "" else name_of(card)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_rename()


func _on_pressed() -> void:
	if _moved:
		_moved = false
		return
	tapped.emit(card)


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	var down := event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if down and (event as InputEventMouseButton).pressed:
		_press_at = (event as InputEventMouseButton).global_position
		_home = position
		_held = true
		_moved = false
	elif event is InputEventMouseMotion and _held:
		var d: Vector2 = (event as InputEventMouseMotion).global_position - _press_at
		if draggable:
			position = _home + d
			_moved = _moved or d.length() > 10.0
		elif d.y < -6.0:
			position.y = _home.y + maxf(d.y, -90.0)
			_moved = _moved or d.y < -FLICK
	elif down and _held:
		_held = false
		var d: Vector2 = (event as InputEventMouseButton).global_position - _press_at
		if draggable and _moved:
			dropped.emit(card, (event as InputEventMouseButton).global_position)
		elif not draggable and d.y < -FLICK:
			_moved = true
			flicked.emit(card)
		elif not draggable:
			position = _home


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if face_up:
		DeckArt.draw_face(self, rect, card, four_colour, dim)
	else:
		DeckArt.draw_back(self, rect)
	if lifted or marked or has_focus():
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.border_color = Chalk.BRASS if (marked or lifted) else Chalk.SLATE_DEEP
		ring.set_border_width_all(3)
		ring.set_corner_radius_all(int(size.x * 0.085) + 2)
		ring.set_expand_margin_all(2)
		ring.anti_aliasing = true
		draw_style_box(ring, rect)
