extends Button
## A card in the player's hand. The button is the part of the card that can be seen and touched; the drawing goes on
## under the next card.

const Cards = preload("res://scripts/cards.gd")
const Palette = preload("res://scripts/palette.gd")

var card := 0
var face := 0
var wide := 74.0
var font: Font
var picked := false


func _init() -> void:
	flat = true
	clip_contents = false
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(k, StyleBoxEmpty.new())


func _draw() -> void:
	var ring := Palette.GOLD if picked else Palette.TEAL if has_focus(true) else Color.TRANSPARENT
	Cards.draw(self, Rect2(0, -7.0 if picked else 0.0, wide, wide * Cards.RATIO), face, font, ring)
