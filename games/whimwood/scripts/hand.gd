extends Control
## The piece in the player's hand. It is drawn once and only moves, a little above the fingertip.

const PieceArt = preload("res://scripts/piece_art.gd")

const ABOVE := Vector2(0, -44)  # clear of the finger

var pal: Dictionary = {}
var tex: Texture2D
var piece: Dictionary = {}
var unit := 1.0


func take(p: Dictionary, at: Vector2) -> void:
	piece = p
	visible = true
	carry(at)
	queue_redraw()


func carry(at: Vector2) -> void:
	global_position = at + ABOVE


func leave() -> void:
	visible = false
	piece = {}


func _draw() -> void:
	if piece.is_empty() or tex == null:
		return
	PieceArt.draw(self, piece, -piece["home"] * unit, unit, tex, pal, 9.0)
