extends Button
## A round button with a drawn mark instead of a word (at least 48 px; accessibility name set
## by whoever makes it).
const Icons = preload("res://scripts/icons.gd")
const Pal = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")

var kind := "help"
var ink := Pal.INK
var lit := false


static func make(icon_kind: String, label: String, fill: Color, mark: Color, across: float = 48.0) -> Button:
	var b: Button = load("res://scripts/icon_button.gd").new()
	b.kind = icon_kind
	b.ink = mark
	b.accessibility_name = label
	b.custom_minimum_size = Vector2(across, across)
	b.size = Vector2(across, across)
	var radius := int(across * 0.5)
	Look.dress(b, {
		"normal": Look.box(fill, radius, mark, 2, Color(0, 0, 0, 0.3), 3, Vector2(0, 2), Vector4.ZERO),
		"hover": Look.box(fill.lightened(0.08), radius, mark, 2, Color(0, 0, 0, 0.3), 3, Vector2(0, 2), Vector4.ZERO),
		"pressed": Look.box(fill.darkened(0.12), radius, mark, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4.ZERO),
		"disabled": Look.box(Color(fill, 0.45), radius, Color(mark, 0.35), 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4.ZERO),
		"focus": Look.focus_ring(Pal.LAMP, radius),
	})
	return b


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size).grow(-size.x * 0.2)
	Icons.draw(self, kind, r, Color(ink, 0.4) if disabled else ink)
	if lit:
		draw_arc(size * 0.5, size.x * 0.5 + 2.0, 0.0, TAU, 40, Pal.LAMP, 2.5, true)
