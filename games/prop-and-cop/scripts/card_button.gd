extends Button
## A card in the player's hand. The button is the part of the card that can be seen and touched; the drawing goes on
## under the next card.

const Cards = preload("res://scripts/cards.gd")
const Palette = preload("res://scripts/palette.gd")

var card := 0
var wide := 74.0
var font: Font
var dim := false
var advised := false


func _init() -> void:
	flat = true
	clip_contents = false
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(k, StyleBoxEmpty.new())


func _draw() -> void:
	var up := -7.0 if advised or is_hovered() and not dim and not DisplayServer.is_touchscreen_available() else 0.0
	var ring := Palette.GOLD if advised else Color.WHITE if has_focus(true) else Color.TRANSPARENT
	Cards.draw(self, Rect2(0, up, wide, wide * Cards.RATIO), card, font, ring, dim)
