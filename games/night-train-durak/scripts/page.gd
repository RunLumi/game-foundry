extends Control
## What the four pages share and nothing more: they cover the screen, scroll, close with one
## tap and hand the focus back to the button that opened them. How each looks is its own file.
const Pal = preload("res://scripts/palette.gd")
const Ui = preload("res://scripts/ui.gd")
const IconButton = preload("res://scripts/icon_button.gd")

signal closed

var ground: ColorRect
var art: Control
var scroll: ScrollContainer
var margin: MarginContainer
var body: VBoxContainer
var close_btn: Button
var _opener: Control = null


func build(fill: Color, close_fill: Color, close_ink: Color) -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	ground = ColorRect.new()
	ground.color = fill
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ground)
	art = Control.new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(func() -> void: paint(art))
	add_child(art)
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	scroll.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: art.queue_redraw())
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	body = Ui.column(margin, 10)
	close_btn = IconButton.make("close", tr("Close"), close_fill, close_ink, 48.0)
	close_btn.name = "CloseButton"
	close_btn.pressed.connect(close)
	add_child(close_btn)
	resized.connect(_fit)
	_fit()


## Each page paints its own paper, leather or night behind its words.
func paint(_on: Control) -> void:
	pass


func top_room() -> int:
	return 64


func _fit() -> void:
	var side := maxf(18.0, (size.x - Pal.MAX_COLUMN) * 0.5 + 18.0)
	margin.add_theme_constant_override("margin_left", int(side))
	margin.add_theme_constant_override("margin_right", int(side))
	margin.add_theme_constant_override("margin_top", top_room())
	margin.add_theme_constant_override("margin_bottom", 28)
	close_btn.position = Vector2(size.x - side + 10.0 - 48.0, 8.0)
	art.queue_redraw()


func open(opener: Control = null) -> void:
	_opener = opener
	visible = true
	scroll.scroll_vertical = 0
	refresh()
	_fit()
	close_btn.grab_focus.call_deferred()


func refresh() -> void:
	pass


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()
	if is_instance_valid(_opener) and _opener.is_visible_in_tree():
		_opener.grab_focus()
