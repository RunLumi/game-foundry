extends Button
## One card on the table or in the hand, as a real button (focus, screen reader, tests).

const Tokens = preload("res://scripts/theme.gd")
const CardArt = preload("res://scripts/card_art.gd")
const Words = preload("res://scripts/words.gd")

var card := -1
var four := false
## Butter ring: the move as it is selected now would use this card.
var chosen := false:
	set(v):
		chosen = v
		queue_redraw()


func setup(c: int, sz: Vector2, four_colour: bool) -> void:
	card = c
	four = four_colour
	Tokens.bare(self, Words.card_name(c))
	custom_minimum_size = sz
	size = sz
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if chosen:
		CardArt.glow(self, r, CardArt.radius(size))
	CardArt.draw_face(self, r, card, four)
	if has_focus():
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.border_color = Tokens.INK
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(CardArt.radius(size))
		draw_style_box(sb, r.grow(-1))


func _notification(what: int) -> void:
	if what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
		queue_redraw()
