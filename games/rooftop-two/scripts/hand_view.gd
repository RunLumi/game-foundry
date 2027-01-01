extends Control
## The player's cards in two rows, lowest first, large enough to read at arm's length. They keep their size as the
## hand gets smaller. Cards that are picked stand higher and have a ring.

signal chosen(card: int)

const Cards = preload("res://scripts/cards.gd")
const CardButton = preload("res://scripts/card_button.gd")
const I18n = preload("res://scripts/i18n.gd")
const Words = preload("res://scripts/words.gd")

const PER_ROW := 7
const SIDE := 10.0
const TOP := 11.0  # a card that is picked rises
const SHOWS := 0.72  # how much of the upper row is seen, in card widths

var font: Font
var buttons: Array = []


## Seven strips and the rest of the last card fill the width; a strip is never narrower than a finger.
static func card_width(width: float) -> float:
	return clampf((width - 2.0 * SIDE) / 4.75, 62.0, 96.0)


static func height_for(width: float) -> float:
	var w := card_width(width)
	return TOP + ceilf(w * (SHOWS + Cards.RATIO)) + 3.0


## `cards` in the order of the rules, `picked` some of them; `faces` what is printed on each.
func show_cards(cards: Array, faces: Array, picked: Array) -> void:
	while buttons.size() > cards.size():
		var gone: Button = buttons.pop_back()
		remove_child(gone)
		gone.queue_free()
	while buttons.size() < cards.size():
		var b := CardButton.new()
		add_child(b)
		buttons.append(b)
		b.pressed.connect(func() -> void: chosen.emit(b.card))
	for i in cards.size():
		var b = buttons[i]
		b.card = cards[i]
		b.face = faces[i]
		b.font = font
		b.picked = cards[i] in picked
		var spoken := Words.card(faces[i])
		b.accessibility_name = I18n.t("%s, selected") % spoken if b.picked else spoken
		b.queue_redraw()
	_place()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_place()


func _place() -> void:
	var w := card_width(size.x)
	var n := buttons.size()
	if n == 0 or size.x < 50.0:
		return
	var upper := mini(PER_ROW, n) if n <= PER_ROW else int(ceilf(n / 2.0))
	for i in n:
		var row := 0 if i < upper else 1
		var in_row := upper if row == 0 else n - upper
		var k := i if row == 0 else i - upper
		var strip := (size.x - 2.0 * SIDE - w) / (PER_ROW - 1)
		var left := (size.x - w - strip * (in_row - 1)) / 2.0
		var top := TOP + (row * w * SHOWS if n > PER_ROW else w * SHOWS * 0.5)
		var b = buttons[i]
		b.wide = w
		b.position = Vector2(left + k * strip, top)
		b.size = Vector2(strip if k < in_row - 1 else w, w * SHOWS if n > PER_ROW and row == 0 else w * Cards.RATIO)
		b.queue_redraw()
