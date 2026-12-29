extends "res://scripts/kit/card_face.gd"
## A playing card of this game: the shared card face, named for screen readers in the player's
## language instead of English.

const R = preload("res://scripts/rules.gd")

var card := 0


func show_card(c: int, l: Dictionary) -> void:
	card = c
	setup(R.RANKS[R.rank(c)], R.SUITS[R.suit(c)], l)
