extends RefCounted
## Dice tray: a walnut panel holding five drawn dice in a gentle arc. It only shows
## the state main.gd owns (faces, kept dice) and reports taps back through main.

const Look = preload("res://scripts/kit/skin.gd")
const DieFace = preload("res://scripts/kit/die_face.gd")
const P = preload("res://scripts/palette.gd")
const Icons = preload("res://scripts/icons.gd")
const I18n = preload("res://scripts/i18n.gd")

## Drop in pixels per die: the outer dice sit lower, so the row reads as an arc.
const ARC := [6, 0, 4, 0, 6]
const DIE_PX := 64
const REST_FACES := [5, 2, 6, 3, 1]

var g: Control
var panel: PanelContainer
var dice: Array = []
var wraps: Array = []
var marks: Array = []
var line_on := false


## The hint's mark: a gold ring round the die and a pointer at its foot, both edged in ink, so it
## reads without colour. Drawn over the die; it takes no taps.
class Mark extends Control:
	func _draw() -> void:
		var s := minf(size.x, size.y)
		var r := Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s))
		for pass_no in 2:
			var ring := StyleBoxFlat.new()
			ring.draw_center = false
			ring.set_corner_radius_all(int(s * 0.22))
			ring.set_border_width_all(7 if pass_no == 0 else 4)
			ring.border_color = P.INK if pass_no == 0 else P.SUN
			draw_style_box(ring, r if pass_no == 0 else r.grow(-1.5))
		Icons.pointer(self, Vector2(size.x * 0.5, r.end.y - 1.0), s * 0.15)


func _init(owner: Control) -> void:
	g = owner


func build(parent: VBoxContainer) -> void:
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(P.TRAY, 22, P.TRAY_EDGE, 3, P.SHADOW, 14,
		Vector2(0, 6), Vector4(4, 8, 4, 8)))
	panel.layout_direction = Control.LAYOUT_DIRECTION_LTR  # dice keep their places in every language
	parent.add_child(panel)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 3)
	panel.add_child(row)
	for i in range(5):
		var wrap := VBoxContainer.new()
		wrap.add_theme_constant_override("separation", 0)
		row.add_child(wrap)
		var drop := Control.new()
		drop.custom_minimum_size = Vector2(0, ARC[i])
		drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(drop)
		var d := DieFace.new()
		d.setup(REST_FACES[i], {"face": P.IVORY, "pip": P.INK, "edge": P.DIE_EDGE,
			"held_ring": P.TERRACOTTA, "scoring": P.SUN, "radius": 14})
		d.custom_minimum_size = Vector2(DIE_PX, DIE_PX)
		d.pressed.connect(g._on_die.bind(i))
		wrap.add_child(d)
		var m := Mark.new()
		m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.visible = false
		d.add_child(m)
		marks.append(m)
		dice.append(d)
		wraps.append(wrap)


func visible_slots() -> Array:
	var out: Array = []
	for d in dice:
		if (d as Control).is_visible_in_tree():
			out.append(d)
	return out


## Shows `faces` (five ints, or empty before a roll), kept dice as a bit mask.
func render(faces: Array, kept: int, live: bool, dimmed: bool) -> void:
	for i in range(5):
		var d: DieFace = dice[i]
		d.reduced_motion = g.reduced_motion
		var has := faces.size() == 5
		var v: int = int(faces[i]) if has else REST_FACES[i]
		d.set_value(v)
		d.held = ((kept >> i) & 1) == 1
		d.scoring = false
		d.disabled = not live
		d.modulate.a = 0.5 if dimmed else 1.0
		var wanted: bool = live and g.advice.has("keep") and int(g.advice["keep"]) != 31 and ((int(g.advice["keep"]) >> i) & 1) == 1
		marks[i].visible = wanted
		var words := I18n.t("Die %d, not rolled yet") % (i + 1) if not has else I18n.t("Die %d shows %d") % [i + 1, v]
		if has and d.held:
			words += ", " + I18n.t("kept")
		if wanted:
			words += ", " + I18n.t("the hint keeps this one")
		d.accessibility_name = words
		d.tooltip_text = ""


## Visual only: dice tumble to their new faces, staggered left to right.
func tumble(indices: Array) -> void:
	for k in range(indices.size()):
		var i: int = int(indices[k])
		var d: DieFace = dice[i]
		d.tumble(d.value, 0.5, k * 0.05)


## Slides the five dice into one straight line (the Yatzy signature). Stays until the next roll.
func line_up() -> void:
	line_on = true
	for i in range(5):
		var d: DieFace = dice[i]
		d.offset_transform_enabled = true
		d.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
		if g.reduced_motion or not g.is_inside_tree():
			d.offset_transform_position = Vector2(0, -ARC[i])
			continue
		var tw := g.create_tween()
		tw.tween_property(d, "offset_transform_position", Vector2(0, -ARC[i]), 0.35) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func reset_line() -> void:
	if not line_on:
		return
	line_on = false
	for d in dice:
		(d as Control).offset_transform_position = Vector2.ZERO
