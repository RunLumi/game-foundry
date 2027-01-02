extends "res://scripts/screen.gd"
## The kitchen drawer: it slides up over the table and holds the switches, each in its own
## compartment, with the language, how the shuffle works, the statistics switch and the
## privacy policy.

const Paint = preload("res://scripts/paint.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

const WOOD := Color("#A87840")
const LINING := Color("#F3EAD4")

var _shown := false
## The drawer slides up once, when it is pulled open, not each time a switch redraws it.
var _open := false


func _init(owner_app: Control) -> void:
	super(owner_app)
	mouse_filter = Control.MOUSE_FILTER_STOP


func build() -> void:
	Feedback.load_settings()
	var dim := Button.new()
	dim.name = "OutsideDrawer"
	var shade := Tokens.flat(Color(0.04, 0.08, 0.07, 0.72), 0, Color(0, 0, 0, 0), 0, 0, 0)
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		dim.add_theme_stylebox_override(k, shade)
	dim.accessibility_name = I18n.t("Shut the drawer")
	dim.focus_mode = Control.FOCUS_NONE
	place(dim, Rect2(Vector2.ZERO, size))
	dim.pressed.connect(func() -> void: app.close_overlay())

	var w := minf(size.x, 460.0)
	var h := minf(size.y - 12.0, 700.0)
	var drawer := Control.new()
	drawer.name = "DrawerBody"
	drawer.mouse_filter = Control.MOUSE_FILTER_STOP
	place(drawer, Rect2((size.x - w) / 2.0, size.y - h, w, h))
	if not _open and not app.still():
		drawer.position.y = size.y
		drawer.create_tween().tween_property(drawer, "position:y", size.y - h, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_open = true
	drawer.draw.connect(func() -> void:
		Paint.wood(drawer, Rect2(Vector2.ZERO, drawer.size), WOOD)
		drawer.draw_rect(Rect2(Vector2.ZERO, Vector2(drawer.size.x, 3)), Color("#D9B076"))
		# The brass knob on the drawer front.
		var c := Vector2(drawer.size.x / 2.0, 30.0)
		drawer.draw_circle(c + Vector2(2, 4), 17.0, Color(0, 0, 0, 0.3), true, -1.0, true)
		drawer.draw_circle(c, 17.0, Color("#B8892F"), true, -1.0, true)
		drawer.draw_circle(c, 10.0, Color("#E0B85A"), true, -1.0, true)
		drawer.draw_circle(c + Vector2(-3, -4), 3.0, Color("#FFF0C0"), true, -1.0, true))
	var lining := Panel.new()
	lining.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lining.add_theme_stylebox_override("panel", Tokens.flat(LINING, 4, Color(0, 0, 0, 0), 0, 0, 0))
	place(lining, Rect2(8, 60, w - 16.0, h - 66.0), drawer)
	var close := icon_button("close", I18n.t("Shut the drawer"), Rect2(w - 62.0, 5, 52, 52), drawer)
	close.name = "CloseDrawer"
	close.pressed.connect(func() -> void:
		app.sound("tap")
		app.close_overlay())
	var label_back := Panel.new()
	label_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label_back.add_theme_stylebox_override("panel", Tokens.flat(Tokens.PAPER, 3, Color(0, 0, 0, 0), 0, 2, 0))
	var title_w := minf(w / 2.0 - 34.0, 150.0)
	place(label_back, Rect2(10, 12, title_w, 38), drawer)
	var title := Tokens.label(I18n.t("Settings"), 20, Tokens.INK, Tokens.title_font(), HORIZONTAL_ALIGNMENT_CENTER, false)
	title.clip_text = true
	place(title, Rect2(10, 12, title_w, 38), drawer)

	var scroll := ScrollContainer.new()
	scroll.name = "DrawerScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	place(scroll, Rect2(14, 66, w - 28.0, h - 74.0), drawer)
	# The lining goes with the contents, so that a scrolled line still lies on it.
	var bed := PanelContainer.new()
	bed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bed.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bed.mouse_filter = Control.MOUSE_FILTER_PASS
	bed.add_theme_stylebox_override("panel", Tokens.flat(LINING, 0, Color(0, 0, 0, 0), 0, 0, 0))
	scroll.add_child(bed)
	var column := VBoxContainer.new()
	column.name = "Compartments"
	column.add_theme_constant_override("separation", 6)
	bed.add_child(column)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	column.add_child(grid)
	var settings: Dictionary = app.game.settings
	var half := floorf((w - 28.0 - 8.0) / 2.0)
	_switch(grid, "sound", I18n.t("Sound"), Feedback.sound_on, half)
	_switch(grid, "haptics", I18n.t("Vibration"), Feedback.haptics_on, half)
	_switch(grid, "large", I18n.t("Larger text"), settings["large"], half)
	_switch(grid, "four", I18n.t("Four-colour suits"), settings["four"], half)
	_switch(grid, "sweeps", I18n.t("Sweeps count"), settings["sweeps"], half)
	_switch(grid, "to_11", I18n.t("Play to 11"), settings["to_11"], half)
	_switch(grid, "calm", I18n.t("Less motion"), settings["calm"], half)
	_pace(grid, half)
	var note := Tokens.label(I18n.t("Sweeps apply from the next deal, the target from the next game."), 16, Tokens.SOFT_INK,
		null, HORIZONTAL_ALIGNMENT_CENTER)
	column.add_child(note)
	_language(column)

	var how := Tokens.paper_button(I18n.t("How the shuffle works"), 18)
	how.name = "ShuffleButton"
	how.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(how)
	var text := Tokens.label(I18n.t("Your phone picks a random number. The order of the 52 cards is worked out from that number alone. A mark made from both is shown before the first card, and after the hand you can open the pack and see them."),
		16, Tokens.INK, null, HORIZONTAL_ALIGNMENT_LEFT)
	text.name = "ShuffleText"
	text.visible = _shown
	column.add_child(text)
	how.pressed.connect(func() -> void:
		_shown = not _shown
		text.visible = _shown)
	# The statistics switch, when this build sends any, and the privacy policy under it.
	var switch := Telemetry.switch_in(column)
	if switch is CheckButton:
		switch.add_theme_font_override("font", Tokens.ui_font())
		switch.add_theme_font_size_override("font_size", Tokens.px(16))
		switch.add_theme_color_override("font_color", Tokens.INK)
		Look.dress_switch(switch, Tokens.ENAMEL_RED, Tokens.SPRING, Tokens.PAPER)


func _compartment(grid: GridContainer, node_name: String, words: String, wide: float) -> Button:
	var b := Button.new()
	b.name = node_name
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tall := Tokens.px(16) * 2.6 + 34.0
	b.custom_minimum_size = Vector2(52, tall)
	var box := Tokens.flat(Tokens.PAPER, 6, WOOD, 2, 0, 0)
	var down := Tokens.flat(Tokens.PAPER_SHADE, 6, WOOD, 2, 0, 0)
	for k in ["normal", "hover", "disabled"]:
		b.add_theme_stylebox_override(k, box)
	b.add_theme_stylebox_override("pressed", box)
	b.add_theme_stylebox_override("hover_pressed", down)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Tokens.INK
	ring.set_border_width_all(3)
	ring.set_corner_radius_all(6)
	b.add_theme_stylebox_override("focus", ring)
	grid.add_child(b)
	var label := Tokens.label(words, 16, Tokens.INK, Tokens.bold_font(), HORIZONTAL_ALIGNMENT_CENTER)
	label.name = "Words"
	place(label, Rect2(4, 1, wide - 8.0, tall - 33.0), b)
	return b


func _switch(grid: GridContainer, key: String, words: String, on: bool, wide: float) -> void:
	var b := _compartment(grid, "Opt_" + key, words, wide)
	b.toggle_mode = true
	b.set_pressed_no_signal(on)
	b.accessibility_name = words
	var state := Tokens.label(I18n.t("On") if on else I18n.t("Off"), 16, Tokens.INK, null, HORIZONTAL_ALIGNMENT_LEFT, false)
	state.name = "State"
	state.clip_text = true
	place(state, Rect2(74, b.custom_minimum_size.y - 31.0, wide - 78.0, 27), b)
	# A little lever switch: where the knob sits says it, as well as the word.
	b.draw.connect(func() -> void:
		var track := Rect2(14, b.size.y - 27.0, 50, 20)
		var pill := Tokens.flat(Tokens.ENAMEL_RED if on else Tokens.PAPER_SHADE, 10, Tokens.INK, 2, 0, 0)
		b.draw_style_box(pill, track)
		var knob := Vector2(track.end.x - 10.0 if on else track.position.x + 10.0, track.get_center().y)
		b.draw_circle(knob, 12.0, Tokens.CARD_WHITE, true, -1.0, true)
		b.draw_arc(knob, 12.0, 0.0, TAU, 24, Tokens.INK, 2.0, true))
	b.toggled.connect(func(value: bool) -> void: _change(key, value))


func _pace(grid: GridContainer, wide: float) -> void:
	var speed := int(app.game.settings["speed"])
	var words: String = [I18n.t("Computer: slow"), I18n.t("Computer: normal"), I18n.t("Computer: quick")][speed]
	var b := _compartment(grid, "Opt_speed", words, wide)
	b.accessibility_name = words
	b.draw.connect(func() -> void:
		var y := b.size.y - 18.0
		for i in 3:
			var c := Vector2(b.size.x / 2.0 + (i - 1) * 26.0, y)
			# One, two or three arrows: how briskly the computer plays.
			var col := Tokens.INK if i <= speed else Color(Tokens.SPRING, 0.5)
			b.draw_colored_polygon(PackedVector2Array([c + Vector2(-7, -8), c + Vector2(8, 0), c + Vector2(-7, 8)]), col))
	b.pressed.connect(func() -> void:
		app.game.settings["speed"] = (speed + 1) % 3
		_apply())


func _language(column: VBoxContainer) -> void:
	var label := Tokens.label(I18n.t("Language"), 18, Tokens.INK, Tokens.bold_font(), HORIZONTAL_ALIGNMENT_CENTER)
	column.add_child(label)
	var pick := OptionButton.new()
	pick.name = "Language"
	pick.accessibility_name = I18n.t("Language")
	pick.custom_minimum_size = Vector2(176, 52)
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.fit_to_longest_item = false
	pick.clip_text = true
	var box := Tokens.flat(Tokens.PAPER, 6, Tokens.SPRING, 2, 0, 8)
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		pick.add_theme_stylebox_override(k, box)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		pick.add_theme_color_override(k, Tokens.INK)
	pick.add_theme_font_override("font", Tokens.ui_font())
	pick.add_theme_font_size_override("font_size", Tokens.px(18))
	var codes: Array = [""]
	pick.add_item(I18n.t("Device language"))
	for entry in I18n.offered():
		codes.append(entry[0])
		pick.add_item(entry[1])
	pick.select(maxi(codes.find(String(app.game.settings["lang"])), 0))
	pick.get_popup().add_theme_font_size_override("font_size", Tokens.px(18))
	pick.get_popup().add_theme_constant_override("v_separation", 22)
	column.add_child(pick)
	pick.item_selected.connect(func(index: int) -> void:
		app.game.settings["lang"] = codes[index]
		app.hold()
		_apply.call_deferred())


func _change(key: String, value: bool) -> void:
	match key:
		"sound":
			Feedback.set_sound(value)
		"haptics":
			Feedback.set_haptics(value)
		_:
			app.game.settings[key] = value
	# Larger text moves every compartment: a second tap must not flip whatever comes under it.
	if key == "large":
		app.hold()
	_apply.call_deferred()


## Saves, then lays the table and the drawer out again with the new choice.
func _apply() -> void:
	var scroll := find_child("DrawerScroll", true, false) as ScrollContainer
	var at := scroll.scroll_vertical if scroll != null else 0
	app.game.save()
	app.apply_settings()
	app.sound("tap")
	if app.screen != null:
		app.screen.rebuild()
	rebuild()
	scroll = find_child("DrawerScroll", true, false) as ScrollContainer
	if scroll != null:
		scroll.set_deferred("scroll_vertical", at)
