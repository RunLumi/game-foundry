extends Control
## A place in the game (the table, a hand, the receipt...). Each lays its own objects out for
## the size it is given and lays them out again when the size changes.

const Tokens = preload("res://scripts/theme.gd")
const I18n = preload("res://scripts/i18n.gd")
const Icons = preload("res://scripts/icons.gd")

var app: Control
var _queued := false
var _built_for := Vector2.ZERO


func _init(owner_app: Control) -> void:
	app = owner_app
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_queue)
	rebuild()


func _queue() -> void:
	if _queued or size == _built_for:
		return
	_queued = true
	rebuild.call_deferred()


func rebuild() -> void:
	_queued = false
	if not is_inside_tree() or size.x < 1.0 or size.y < 1.0:
		return
	_built_for = size
	for child in get_children():
		remove_child(child)
		child.queue_free()
	build()


## Override: create the children for `size`.
func build() -> void:
	pass


## Sized before it joins the tree: a wrapping label sized afterwards keeps the height it
## would have at no width at all.
func place(node: Control, rect: Rect2, parent: Control = null) -> Control:
	node.position = rect.position
	node.size = rect.size
	(parent if parent != null else self).add_child(node)
	node.position = rect.position
	node.size = rect.size
	return node


## A round paper button that shows a drawn picture; `said` is its name for a screen reader.
func icon_button(kind: String, said: String, rect: Rect2, parent: Control = null, ink: Color = Tokens.INK) -> Button:
	var b := Button.new()
	b.accessibility_name = said
	b.focus_mode = Control.FOCUS_ALL
	var normal := Tokens.flat(Tokens.PAPER, int(minf(rect.size.x, rect.size.y) / 2.0), Tokens.PAPER.darkened(0.3), 1, 3, 0)
	var down := Tokens.flat(Tokens.PAPER_SHADE, int(minf(rect.size.x, rect.size.y) / 2.0), Tokens.PAPER.darkened(0.4), 1, 1, 0)
	for k in ["normal", "hover", "disabled"]:
		b.add_theme_stylebox_override(k, normal)
	b.add_theme_stylebox_override("pressed", down)
	b.add_theme_stylebox_override("hover_pressed", down)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Tokens.BUTTER
	ring.set_border_width_all(3)
	ring.set_corner_radius_all(int(minf(rect.size.x, rect.size.y) / 2.0))
	b.add_theme_stylebox_override("focus", ring)
	b.draw.connect(func() -> void:
		Icons.draw(b, kind, Rect2(Vector2.ZERO, b.size).grow(-b.size.x * 0.17), ink))
	place(b, rect, parent)
	return b
