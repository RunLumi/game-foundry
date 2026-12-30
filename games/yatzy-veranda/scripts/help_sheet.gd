extends RefCounted
## Content of the "?" help sheet: how to play in drawn steps, a key for every mark the play
## screen can show, "Why?" for the last hint or the underlined box, and the boxes in full. The
## art uses the game's own die, fonts and marks. Static only; holds no state.

const P = preload("res://scripts/palette.gd")
const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const DieFace = preload("res://scripts/kit/die_face.gd")
const I18n = preload("res://scripts/i18n.gd")
const Words = preload("res://scripts/words.gd")
const Icons = preload("res://scripts/icons.gd")
const Tray = preload("res://scripts/tray.gd")
const CardView = preload("res://scripts/card.gd")
const Vine = preload("res://scripts/vine.gd")

const NO_WHY := "Roll the dice first. Then the light bulb marks the best choice, and the reason is here."
const STEPS := ["Roll up to three times.", "Tap dice to keep them.", "Tap a box to score. Each box is used once."]
## Key rows: icon kind and the line beside it.
const KEYS := [
	["kept", "Raised die with a ring: it stays when you roll"],
	["hint_die", "Gold ring with a pointer: the hint keeps this die"],
	["preview", "Slanted number with +: what this box gives now"],
	["best", "Underlined: the most points you can take now"],
	["hint_box", "Gold frame with a pointer: the hint takes this box"],
	["scored", "Upright number: written down"],
	["zero", "0 with a dash: written down as zero"],
	["track", "Bar: points towards the bonus. The notch is an even pace"],
	["bulb", "Light bulb: a hint. It never plays for you"],
	["undo", "Arrow: takes back your last score until the next roll"],
	["vine", "The vine: a leaf for each finished game, a flower for the bonus, a lantern for a Yatzy"],
]
## Each lower box with dice that fill it and what it gives.
const BOXES := {
	R.CLASSIC: [["three_kind", [4, 4, 4, 1, 6], "all dice added"], ["four_kind", [2, 2, 2, 2, 5], "all dice added"],
		["full_house", [3, 3, 3, 6, 6], "25"], ["small_straight", [1, 2, 3, 4, 6], "30"], ["large_straight", [2, 3, 4, 5, 6], "40"],
		["yatzy", [5, 5, 5, 5, 5], "50"], ["chance", [1, 3, 4, 6, 6], "all dice added"]],
	R.NORDIC: [["one_pair", [5, 5, 1, 3, 6], "the pair added"], ["two_pairs", [2, 2, 6, 6, 1], "both pairs added"],
		["three_kind", [4, 4, 4, 1, 6], "the three added"], ["four_kind", [2, 2, 2, 2, 5], "the four added"],
		["small_straight", [1, 2, 3, 4, 5], "15"], ["large_straight", [2, 3, 4, 5, 6], "20"],
		["full_house", [3, 3, 3, 6, 6], "all dice added"], ["chance", [1, 3, 4, 6, 6], "all dice added"], ["yatzy", [5, 5, 5, 5, 5], "50"]],
}
const DIE_PX := 40
const KEY_ART := Vector2(84, 46)


static func fill(inner: VBoxContainer, g: Control, why: String) -> void:
	Look.label(inner, I18n.t("How to play"), g.f_display, 28, P.TERRACOTTA)
	for k in STEPS.size():
		var row := _row(inner)
		var art := HBoxContainer.new()
		art.custom_minimum_size = Vector2(KEY_ART.x, 46)
		art.add_theme_constant_override("separation", 4)
		art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(art)
		_step_art(art, g, k)
		Look.label(row, I18n.t(STEPS[k]), g.f_ui, 17, P.INK)
	_caps(inner, g, I18n.t("Why?"))
	var line := Look.label(inner, why if why != "" else I18n.t(NO_WHY), g.f_ui_bold, 17, P.INK)
	line.name = "WhyLabel"
	_caps(inner, g, I18n.t("On the play screen"))
	for key in KEYS:
		inner.add_child(_key_row(g, key))
	_boxes(inner, g)


static func _row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	return row


static func _caps(inner: VBoxContainer, g: Control, text: String) -> void:
	var l := Look.label(inner, text, g.f_ui_bold, 16, P.PENCIL)
	l.uppercase = true


## The boxes of the card on the table: name, dice that fill it, what it gives.
static func _boxes(inner: VBoxContainer, g: Control) -> void:
	_caps(inner, g, "%s: %s" % [I18n.t(P.STYLE_NAMES[g.style]), I18n.t("the boxes")])
	Look.label(inner, I18n.t("Ones to Sixes: add the dice of that number. 63 or more together earn +%d.") % R.UPPER_BONUS[g.style], g.f_ui, 17, P.INK)
	for entry in BOXES[g.style]:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		inner.add_child(v)
		Look.label(v, "%s: %s" % [Words.box(entry[0]), I18n.t(entry[2]) if not String(entry[2]).is_valid_int() else entry[2]], g.f_ui_bold, 17, P.INK)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		row.layout_direction = Control.LAYOUT_DIRECTION_LTR
		v.add_child(row)
		for n in entry[1]:
			_die(row, n, false, 30)
	if g.style == R.CLASSIC:
		Look.label(inner, I18n.t("Extra Yatzy: with 50 in the Yatzy box, five alike earn +100. They go in their own number box; if that is full, in any lower box."), g.f_ui, 17, P.INK)


static func _die(parent: Control, value: int, held: bool, px: int = DIE_PX) -> DieFace:
	var d := DieFace.new()
	d.setup(value, {"face": P.IVORY, "pip": P.INK, "edge": P.DIE_EDGE, "held_ring": P.TERRACOTTA,
		"scoring": P.SUN, "radius": int(px * 0.22)})
	d.custom_minimum_size = Vector2(px, px)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	d.disabled = true
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.focus_mode = Control.FOCUS_NONE
	d.held = held
	d.accessibility_name = str(value)
	d.tooltip_text = ""
	parent.add_child(d)
	return d


static func _step_art(art: HBoxContainer, g: Control, step: int) -> void:
	match step:
		0:
			_die(art, 5, false)
			_die(art, 2, false)
		1:
			_die(art, 6, true)
			_die(art, 3, false)
		2:
			_number(_chip(art), g, "preview", "+25")


static func _chip(parent: Control) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", Look.box(P.CARD, 8, Color(0.31, 0.2, 0.1, 0.3), 1,
		Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(12, 4, 12, 4)))
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(chip)
	return chip


## A number in the style the card gives it.
static func _number(parent: Control, g: Control, kind: String, text: String) -> void:
	var holder := VBoxContainer.new()
	holder.add_theme_constant_override("separation", 0)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(holder)
	var preview: bool = kind == "preview" or kind == "best"
	var f: Font = g.card_view.f_preview if preview else g.f_num
	var l := Look.label(holder, text, f, 20, P.PENCIL if preview else P.INK, HORIZONTAL_ALIGNMENT_CENTER, false)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if kind == "best" or kind == "zero":
		var bar := ColorRect.new()
		bar.color = P.TERRACOTTA if kind == "best" else P.INK
		bar.custom_minimum_size = Vector2(14 if kind == "zero" else 44, 3 if kind == "best" else 2)
		bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(bar)


static func _overlay(mark: Control, on: Control) -> void:
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	on.add_child(mark)


static func _key_row(g: Control, key: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var text := I18n.t(key[1])
	row.accessibility_name = text
	row.add_to_group("help_key")
	var icon := CenterContainer.new()
	icon.custom_minimum_size = KEY_ART
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	match String(key[0]):
		"kept":
			_die(icon, 4, true)
		"hint_die":
			_overlay(Tray.Mark.new(), _die(icon, 6, false, 44))
		"preview":
			_number(icon, g, "preview", "+12")
		"best":
			_number(icon, g, "best", "+25")
		"hint_box":
			var box := Control.new()
			box.custom_minimum_size = Vector2(72, 38)
			box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon.add_child(box)
			_overlay(CardView.Mark.new(), box)
		"scored":
			_number(icon, g, "scored", "18")
		"zero":
			_number(icon, g, "zero", "0")
		"track":
			var track := CardView.Track.new()
			track.share = 0.55
			track.pace = 0.4
			track.custom_minimum_size = Vector2(76, 9)
			icon.add_child(track)
		"bulb", "undo":
			var sign_icon := Icons.new()
			sign_icon.kind = key[0]
			sign_icon.ink = P.INK
			sign_icon.glow = P.SUN
			sign_icon.custom_minimum_size = Vector2(46, 46)
			sign_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon.add_child(sign_icon)
		"vine":
			var vine := Vine.new()
			vine.custom_minimum_size = Vector2(KEY_ART.x, 46)
			vine.setup([0, 1, 2], 0, false, "")
			icon.add_child(vine)
	Look.label(row, text, g.f_ui, 17, P.INK)
	return row
