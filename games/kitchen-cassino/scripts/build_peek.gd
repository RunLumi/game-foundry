extends Control
## The cards of one build, side by side on the slip, each large enough to read: a build of six
## or more is too tightly stepped on the table for every index to show.

const Tokens = preload("res://scripts/theme.gd")
const CardArt = preload("res://scripts/card_art.gd")
const Paint = preload("res://scripts/paint.gd")
const Rules = preload("res://scripts/rules.gd")
const Words = preload("res://scripts/words.gd")

const GAP := 3.0
const WIDEST := 40.0

var cards: Array = []
var four := false
var column := WIDEST
var font_px := 24


## Call once the control has its size.
func setup(build_cards: Array, four_colour: bool, said: String) -> void:
	cards = build_cards.duplicate()
	four = four_colour
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	accessibility_name = said
	var names := PackedStringArray()
	for c in cards:
		names.append(Words.card_name(int(c)))
	accessibility_description = ", ".join(names)
	column = floorf(minf(WIDEST, (size.x - GAP * maxi(cards.size() - 1, 0)) / maxi(cards.size(), 1)))
	font_px = int(clampf(round(column * 0.6), Tokens.FLOOR, 24))
	set_meta("cards", cards)
	set_meta("column", column)
	set_meta("font", font_px)
	queue_redraw()


func _draw() -> void:
	var tall := minf(size.y, column * 1.42)
	var x := (size.x - cards.size() * column - maxi(cards.size() - 1, 0) * GAP) / 2.0
	var font := Tokens.title_font()
	for c in cards:
		var r := Rect2(x, (size.y - tall) / 2.0, column, tall)
		CardArt.stock(self, r, 1.0)
		var ink := CardArt.ink_of(int(c), four)
		Paint.text_centred(self, font, Vector2(r.get_center().x, r.position.y + tall * 0.33), CardArt.rank_text(int(c)), font_px, ink, column - 3.0)
		Paint.draw_suit(self, Rules.suit(int(c)), Vector2(r.get_center().x, r.position.y + tall * 0.72), minf(tall * 0.34, column * 0.7), ink)
		x += column + GAP
