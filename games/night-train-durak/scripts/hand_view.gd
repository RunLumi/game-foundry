extends Control
## The player's hand: fanned, sorted by suit with the trumps last and set apart by a gap.
## Cards that may be played now stand a little higher; the others are dimmed but readable.
## A second and a third row begin as soon as one row could not show 44 px of every card.
const Pal = preload("res://scripts/palette.gd")
const Cards = preload("res://scripts/cards.gd")
const CardView = preload("res://scripts/card_view.gd")
const Fly = preload("res://scripts/fly.gd")

signal card_tapped(card: int)

const MAX_ROWS := 3
const RAISE := 10.0
const TRUMP_GAP := 12.0
const SIDE := 4.0          # free space left and right of the cards
const STRIP := 44.0        # what every card shows of itself, across and down, at least
const NARROWEST := 56.0

var nodes := {}          # card -> CardView
var order: Array = []
var trump := 0
var playable: Array = []
var picked := -1
var hinted := -1
var four := false
var live := false        # false while the others play: nothing is raised or dimmed
var card_w := 62.0
var tall := 600.0
var last_centre := {}    # card -> where it was last seen (global), for the flight to the table


func _ready() -> void:
	resized.connect(arrange)


## Cards grow a little on a tall screen, where the table has room to spare.
static func width_for(column: float, tall: float = 600.0) -> float:
	return floorf(clampf(column * 0.165 + maxf(0.0, tall - 700.0) * 0.06, NARROWEST, 84.0))


## How `n` cards are laid in a column this wide: [rows, cards in a full row, card width]. A second and a third row
## begin as soon as one row could not show 44 px of every card; the cards get a little narrower before that.
## Only past three full rows do the cards show less.
static func plan(n: int, column: float, tall: float = 600.0) -> Array:
	var base := width_for(column, tall)
	var room := column - SIDE * 2.0
	for rows in range(1, MAX_ROWS + 1):
		var per := int(ceil(n / float(rows)))
		var fits := room - STRIP * (per - 1)
		if fits >= NARROWEST:
			return [rows, per, floorf(minf(base, fits))]
	return [MAX_ROWS, int(ceil(n / float(MAX_ROWS))), NARROWEST]


static func rows_for(n: int, column: float = 375.0, tall: float = 600.0) -> int:
	return plan(n, column, tall)[0]


## From the top of one row to the top of the next: the corner index and its suit mark stay in sight, and 44 px.
static func row_step(w: float) -> float:
	return maxf(STRIP, ceilf(Cards.index_size(w).y) + 3.0)


static func height_for(n: int, column: float, tall: float = 600.0) -> float:
	var p := plan(n, column, tall)
	var w: float = p[2]
	return w * Cards.ASPECT + (int(p[0]) - 1) * row_step(w) + RAISE + 8.0


func show_hand(cards: Array, trump_suit: int, can_play: Array, picked_card: int, hint_card: int, is_four: bool, is_live: bool) -> Array:
	var arrived: Array = []
	trump = trump_suit
	playable = can_play
	picked = picked_card
	hinted = hint_card
	four = is_four
	live = is_live
	for card: int in cards:
		if not nodes.has(card):
			var c: Button = CardView.new()
			c.pressed.connect(func() -> void: card_tapped.emit(card))
			add_child(c)
			nodes[card] = c
			c.show_card(card)
			c.visible = false
		if not order.has(card):
			arrived.append(card)
	for card: int in order:
		if not cards.has(card) and nodes.has(card):
			var gone: Control = nodes[card]
			last_centre[card] = gone.get_global_rect().get_center()
			gone.visible = false
	order = cards.duplicate()
	arrange()
	return arrived


func node_of(card: int) -> Control:
	return nodes.get(card)


func centre_of(card: int) -> Vector2:
	if order.has(card) and nodes.has(card):
		return (nodes[card] as Control).get_global_rect().get_center()
	return last_centre.get(card, get_global_rect().get_center())


func arrange() -> void:
	var n := order.size()
	if n == 0 or size.x <= 0.0:
		return
	var p := plan(n, size.x, tall)
	var rows: int = p[0]
	var per: int = p[1]
	card_w = p[2]
	var ch := card_w * Cards.ASPECT
	var room := size.x - SIDE * 2.0
	var down := row_step(card_w)
	var at := 0
	for r in rows:
		var cards: Array = order.slice(at, mini(n, at + per)) if r < rows - 1 else order.slice(at)
		at += cards.size()
		var k := cards.size()
		var gap_at := -1
		for i in k:
			if Cards.suit_of(cards[i]) == trump and i > 0 and Cards.suit_of(cards[i - 1]) != trump:
				gap_at = i
		# The gap before the trumps is kept only where every card still shows 44 px.
		var extra := TRUMP_GAP if gap_at > 0 and (k <= 1 or (room - card_w - TRUMP_GAP) / (k - 1) >= STRIP) else 0.0
		# Side by side while there is room; overlapping only as much as the row needs.
		var step := 0.0 if k <= 1 else minf(card_w + 2.0, (room - card_w - extra) / (k - 1))
		var total := card_w + step * (k - 1) + extra
		var x := (size.x - total) * 0.5
		var y := RAISE + 4.0 + r * down
		for i in k:
			var card: int = cards[i]
			var c: Button = nodes[card]
			# In one row a playable card stands higher. In several rows it would cover the index of the card
			# above it, so there the cards that cannot be played are only dimmed.
			var lifted := rows == 1 and live and (playable.has(card) or card == picked)
			c.visible = true
			c.custom_minimum_size = Vector2(card_w, ch)
			c.size = Vector2(card_w, ch)
			c.position = Vector2(x + i * step + (extra if extra > 0.0 and i >= gap_at else 0.0), y - (RAISE if lifted else 0.0) - (6.0 if card == picked and rows == 1 else 0.0))
			c.set_look(live and not playable.has(card), card == hinted, card == picked, four)
			move_child(c, -1)
