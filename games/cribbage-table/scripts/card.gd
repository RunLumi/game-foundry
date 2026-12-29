extends "res://scripts/kit/card_face.gd"
## A playing card of this game: the shared card face, named for screen readers in the player's
## language instead of English.

const R = preload("res://scripts/rules.gd")

var card := 0
var hidden_name := ""  # what a face-down card is called: whose hand or crib it lies in


func show_card(c: int, l: Dictionary) -> void:
	card = c
	setup(R.RANKS[R.rank(c) - 1], R.SUITS[R.suit(c)], l)


func _update_name() -> void:
	accessibility_name = hidden_name if face_down else R.name_card(card)
	tooltip_text = accessibility_name
