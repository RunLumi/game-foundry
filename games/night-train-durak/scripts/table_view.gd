extends Control
## The compartment's little table: six places in two rows of three (a defence card lies slanted
## over its attack card), the deck lying across the trump card on the left, the pile of beaten
## cards on the right. The cream laminate itself is a ColorRect behind this control.
const Pal = preload("res://scripts/palette.gd")
const Fonts = preload("res://scripts/fonts.gd")
const Icons = preload("res://scripts/icons.gd")
const Cards = preload("res://scripts/cards.gd")
const CardView = preload("res://scripts/card_view.gd")
const Words = preload("res://scripts/words.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Display = preload("res://scripts/kit/display.gd")

signal place_tapped(index: int)
signal discard_tapped
signal transfer_tapped

var head := 66.0          # room at the top for the glasses
var foot := 52.0          # room at the bottom for the status line
var attack: Array = []    # six CardViews
var defence: Array = []   # six CardViews
var discard: Button
var pass_on: Button
var card_w := 50.0
var shown: Array = []     # the pairs on screen
var talon := 0
var trump := 0
var trump_card := -1
var beaten := 0
var teas := 0
var four := false
var lead_place := false   # a dashed first place: it is the player's lead
var still := false
var tight := false        # a small screen under a large hand: rows and slanted cards move closer
var stacked := false      # the deck and the pile lie in a row above the places (tall screens)
var deck_w := 50.0        # width of the cards of the deck and the pile
var deck: Control         # no picture of its own: the place and the name of the deck for a screen reader
var _area := Rect2()
var _deck_at := Vector2.ZERO   # left edge and middle line of the deck

const LAP := 0.25
const LAP_TIGHT := 0.2
const STACK_GAP := 10.0
const DECK_ROWS := 1.34       # the deck lying across its trump card, in card heights
const DECK_WIDEST := 66.0
const DECK_SHARE := 0.82      # stacked, the deck and the pile are a little smaller than the cards in play


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 6:
		for list in [attack, defence]:
			var c: Button = CardView.new()
			c.visible = false
			add_child(c)
			list.append(c)
		attack[i].pressed.connect(func() -> void: place_tapped.emit(i))
		defence[i].tilt = 0.12
		defence[i].mouse_filter = Control.MOUSE_FILTER_IGNORE
		defence[i].focus_mode = Control.FOCUS_NONE
	deck = Control.new()
	deck.name = "Deck"
	deck.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(deck)
	discard = _plain_button()
	discard.draw.connect(_draw_discard)
	discard.pressed.connect(func() -> void: discard_tapped.emit())
	pass_on = _plain_button()
	pass_on.accessibility_name = tr("Pass it on")
	pass_on.draw.connect(_draw_pass_on)
	pass_on.pressed.connect(func() -> void: transfer_tapped.emit())
	pass_on.visible = false
	# Card order: each defence card over its attack card.
	for i in 6:
		move_child(attack[i], -1)
		move_child(defence[i], -1)
	resized.connect(arrange)


func _plain_button() -> Button:
	var b := Button.new()
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(state, empty)
	b.add_theme_stylebox_override("focus", Look.focus_ring(Pal.GREEN_DARK, 6))
	add_child(b)
	return b


## The widest card an area this big can show, and how: [card width, stacked]. Side by side the deck lies left of
## the six places and the pile right of them; stacked (a tall screen) they lie in a row above the places, which
## can then be much larger. `tight` lets the slanted defence cards and the rows move closer.
static func fit(area: Vector2, is_tight: bool) -> Array:
	var rows := 2.0 * (1.0 + (LAP_TIGHT if is_tight else LAP))
	var gap := 4.0 if is_tight else 8.0
	var side := minf((area.x - 28.0) / 6.06, (area.y - gap) / rows / Cards.ASPECT)
	var high := (area.y - gap - STACK_GAP) / (rows + DECK_ROWS * DECK_SHARE) / Cards.ASPECT
	if high * DECK_SHARE > DECK_WIDEST:
		high = (area.y - gap - STACK_GAP - DECK_ROWS * DECK_WIDEST * Cards.ASPECT) / rows / Cards.ASPECT
	var stack := minf((area.x - 12.0) / 3.66, high)
	if stack > side + 4.0:
		return [floorf(clampf(stack, 30.0, 84.0)), true]
	return [floorf(clampf(side, 30.0, 84.0)), false]


func arrange() -> void:
	_area = Rect2(12.0, head, size.x - 24.0, size.y - head - foot - 10.0)
	var best := fit(_area.size, tight)
	card_w = best[0]
	stacked = best[1]
	deck_w = floorf(minf(card_w * DECK_SHARE, DECK_WIDEST)) if stacked else card_w
	var ch := card_w * Cards.ASPECT
	var dch := deck_w * Cards.ASPECT
	var lap := LAP_TIGHT if tight else LAP
	var gap := 4.0 if tight else 8.0
	var place_w := card_w * 1.22
	var grid_w := place_w * 3.0 + 12.0
	var row_h := ch * (1.0 + lap)
	var left: float
	var top: float
	var dw := maxf(44.0, deck_w * 1.1)
	var dh := maxf(44.0, dch * 1.1)
	discard.size = Vector2(dw, dh)
	if stacked:
		left = _area.position.x + (_area.size.x - grid_w) * 0.5
		var band := dch * DECK_ROWS
		var free := maxf(0.0, _area.size.y - band - STACK_GAP - row_h * 2.0 - gap)
		var band_top := _area.position.y + free * 0.4
		top = band_top + band + STACK_GAP
		_deck_at = Vector2(left, band_top + dch * 0.78)
		discard.position = Vector2(left + grid_w - dw, band_top + (band - dh) * 0.5)
	else:
		left = _area.position.x + card_w * 1.4 + 8.0
		left += maxf(0.0, (_area.size.x - card_w * 2.4 - 16.0 - grid_w) * 0.5)
		top = _area.position.y + maxf(0.0, (_area.size.y - row_h * 2.0 - gap) * 0.5)
		if _area.size.y >= row_h * 3.0 + 16.0:
			# Room to spare: the first row sits in the middle, the second under it.
			top = _area.get_center().y - row_h * 0.5
		_deck_at = Vector2(_area.position.x, _area.get_center().y)
		discard.position = Vector2(_area.end.x - dw, _area.get_center().y - dh * 0.5)
	for i in 6:
		var at := Vector2(left + (i % 3) * (place_w + 6.0), top + (i / 3) * (row_h + gap))
		for pair in [[attack[i], Vector2.ZERO], [defence[i], Vector2(card_w * 0.22, ch * lap)]]:
			var c: Control = pair[0]
			c.position = at + pair[1]
			c.custom_minimum_size = Vector2(card_w, ch)
			c.size = Vector2(card_w, ch)
	deck.position = Vector2(_deck_at.x, _deck_at.y - dch * 0.78)
	deck.size = Vector2(dch + (40.0 if stacked else 0.0), dch * DECK_ROWS + (0.0 if stacked else 26.0))
	pass_on.size = Vector2(maxf(44.0, card_w), maxf(44.0, ch))
	_place_pass_on()
	queue_redraw()


func _place_pass_on() -> void:
	var i := mini(shown.size(), 5)
	pass_on.position = attack[i].position


func place_rect(index: int, defending: bool) -> Rect2:
	var c: Control = defence[index] if defending else attack[index]
	return c.get_global_rect()


func deck_point() -> Vector2:
	return global_position + _deck_at + Vector2(deck_w * 0.7, 0.0)


func discard_point() -> Vector2:
	return discard.get_global_rect().get_center()


## Shows the table of state `s`. Returns the places that are new since the last call, as
## [index, defending] pairs, so the caller can let those cards travel in.
func show_state(s: Dictionary, pairs: Array, is_four: bool, owed: int, may_lead: bool, can_tap: bool) -> Array:
	var fresh: Array = []
	four = is_four
	teas = owed
	lead_place = may_lead and pairs.is_empty()
	for i in 6:
		var a: Button = attack[i]
		var d: Button = defence[i]
		var now: Array = pairs[i] if i < pairs.size() else [-1, -1]
		var was: Array = shown[i] if i < shown.size() else [-1, -1]
		a.visible = int(now[0]) >= 0
		d.visible = int(now[1]) >= 0
		if a.visible:
			a.show_card(int(now[0]))
			a.set_look(false, false, false, four)
			a.disabled = not can_tap or d.visible
			if int(was[0]) != int(now[0]):
				fresh.append([i, false])
		if d.visible:
			d.show_card(int(now[1]))
			d.set_look(false, false, false, four)
			if int(was[1]) != int(now[1]):
				fresh.append([i, true])
	shown = pairs.duplicate(true)
	talon = (s["talon"] as Array).size()
	trump = s["trump"]
	trump_card = s["trump_card"]
	beaten = (s["discard"] as Array).size()
	discard.accessibility_name = tr("Beaten cards: %d") % beaten
	deck.accessibility_name = deck_words()
	_place_pass_on()
	discard.queue_redraw()
	queue_redraw()
	return fresh


## "Hearts are trump. Cards left in the deck: 8"
func deck_words() -> String:
	return tr(Words.SUIT_TRUMP[clampi(trump, 0, 3)]) + " " + (tr("Cards left in the deck: %d") % talon)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var ink: Color = Pal.HC_BLACK if Display.high_contrast else Pal.INK
	# The laminate's faint speckle, then the rounded metal rim along the near edge.
	var rad := 22.0
	for corner in 2:
		var cx := rad if corner == 0 else w - rad
		var mask := PackedVector2Array([Vector2(0.0 if corner == 0 else w, h - rad - 1.0)])
		for k in 7:
			var a := (PI - PI * 0.5 * k / 6.0) if corner == 0 else (PI * 0.5 * k / 6.0)
			mask.append(Vector2(cx, h - rad) + Vector2(cos(a), sin(a)) * rad)
		mask.append(Vector2(0.0 if corner == 0 else w, h + 1.0))
		draw_colored_polygon(mask, Pal.LEATHER)
	var rim := PackedVector2Array([Vector2(2.5, 0)])
	for k in 9:
		var a := PI - PI * 0.5 * k / 8.0
		rim.append(Vector2(rad, h - rad) + Vector2(cos(a), sin(a)) * (rad - 2.5))
	for k in 9:
		var a := PI * 0.5 - PI * 0.5 * k / 8.0
		rim.append(Vector2(w - rad, h - rad) + Vector2(cos(a), sin(a)) * (rad - 2.5))
	rim.append(Vector2(w - 2.5, 0))
	draw_polyline(rim, Pal.RIM_DARK, 6.0, true)
	draw_polyline(rim, Pal.RIM, 4.0, true)
	var shine := PackedVector2Array()
	for p in rim:
		shine.append(p + Vector2(0, -1.2))
	draw_polyline(shine, Color(Pal.RIM_LIGHT, 0.8), 1.2, true)
	# The far edge, where the glasses stand, and the laminate's printed border.
	draw_line(Vector2(6, head - 2.0), Vector2(w - 6, head - 2.0), Color(Pal.TABLE_SHADE, 0.9), 2.0)
	var inset := Look.box(Color(0, 0, 0, 0), 14, Pal.TABLE_SHADE, 1)
	inset.draw_center = false
	draw_style_box(inset, Rect2(12.0, head + 6.0, w - 24.0, h - head - 20.0))
	if lead_place:
		Cards.place(self, Rect2(attack[0].position, attack[0].size), Color(ink, 0.45))
	_draw_deck(ink)
	if teas > 0:
		var g := Rect2(_area.end.x - 34.0, discard.position.y + discard.size.y + 4.0, 13.0, 19.0)
		if stacked:
			g.position = Vector2(discard.position.x - 40.0, discard.position.y + discard.size.y - 21.0)
		if g.end.y < size.y - foot:
			Icons.glass(self, g, 0.85, ink)
			draw_string(Fonts.display(600), g.position + Vector2(18.0, 16.0), str(teas), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)


func _draw_deck(ink: Color) -> void:
	var cw := deck_w
	var ch := cw * Cards.ASPECT
	var x := _deck_at.x
	var cy := _deck_at.y
	var f := Fonts.display(600)
	var px := 25 if Display.large_text else 20
	if talon <= 0:
		# The deck is gone: the trump suit stays as one large mark.
		var c := Vector2(x + cw * 0.7, cy - (ch * 0.1 if stacked else 0.0))
		draw_arc(c, cw * 0.62, 0.0, TAU, 40, Color(ink, 0.35), 1.5, true)
		Cards.pip(self, trump, c, cw * 0.8, Cards.ink(trump, four))
		return
	var face := Rect2(x + cw * 0.2, cy - ch * 0.78, cw, ch)
	Cards.face(self, face, trump_card, four, 1.0)
	if talon > 1:
		var layers := clampi(talon / 6 + 1, 1, 4)
		for i in layers:
			draw_set_transform(Vector2(x + ch * 0.5, cy + ch * 0.2 - i * 1.5), PI * 0.5, Vector2.ONE)
			Cards.back(self, Rect2(-cw * 0.5, -ch * 0.5, cw, ch), 1.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var text := str(talon)
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if stacked:
		# No room under the deck: the number stands beside it.
		draw_string(f, Vector2(x + ch + 8.0, cy + ch * 0.2 + f.get_ascent(px) * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
	else:
		draw_string(f, Vector2(x + ch * 0.5 - tw * 0.5, cy + ch * 0.2 + cw * 0.5 + px + 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


func _draw_discard() -> void:
	var ink: Color = Pal.HC_BLACK if Display.high_contrast else Pal.INK
	var s := discard.size
	var cw := minf(deck_w, s.x) * 0.86
	var ch := cw * Cards.ASPECT
	if beaten <= 0:
		Cards.place(discard, Rect2((s - Vector2(cw, ch)) * 0.5, Vector2(cw, ch)), Color(ink, 0.35))
		return
	var turns := [0.32, -0.2, 0.08]
	for i in mini(3, 1 + beaten / 4):
		discard.draw_set_transform(s * 0.5 + Vector2(i * 1.5 - 1.5, 0), turns[i], Vector2.ONE)
		Cards.back(discard, Rect2(-cw * 0.5, -ch * 0.5, cw, ch), 1.0)
	discard.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var f := Fonts.display(600)
	var px := 25 if Display.large_text else 20
	var text := str(beaten)
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var plate := Rect2(s.x * 0.5 - tw * 0.5 - 6.0, s.y * 0.5 - px * 0.62, tw + 12.0, px * 1.24)
	discard.draw_style_box(Look.box(Pal.CARD, 6, ink, 1), plate)
	discard.draw_string(f, Vector2(s.x * 0.5 - tw * 0.5, s.y * 0.5 + f.get_ascent(px) * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


func _draw_pass_on() -> void:
	var r := Rect2(Vector2.ZERO, pass_on.size)
	Cards.place(pass_on, r.grow(-1.0), Pal.GREEN_DARK)
	Icons.draw(pass_on, "arrow", Rect2(r.get_center() - Vector2(14, 14), Vector2(28, 28)), Pal.GREEN_DARK)


## The cards of a finished bout leave: to the pile on the right, or to whoever picked them up.
func sweep(pairs: Array, to: Vector2, layer: Control) -> void:
	for i in mini(pairs.size(), 6):
		for k in 2:
			var card: int = pairs[i][k]
			if card < 0:
				continue
			var source: Control = defence[i] if k == 1 else attack[i]
			var ghost: Button = CardView.new()
			ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ghost.focus_mode = Control.FOCUS_NONE
			ghost.disabled = true
			layer.add_child(ghost)
			ghost.size = source.size
			ghost.global_position = source.global_position
			ghost.show_card(card)
			ghost.four = four
			var tw := ghost.create_tween()
			if still:
				tw.tween_property(ghost, "modulate:a", 0.0, Pal.SWEEP_MS / 1000.0)
			else:
				tw.set_parallel(true)
				tw.tween_property(ghost, "global_position", to - ghost.size * 0.5, Pal.SWEEP_MS / 1000.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN).set_delay(i * 0.02)
				tw.tween_property(ghost, "modulate:a", 0.0, 0.08).set_delay(Pal.SWEEP_MS / 1000.0 - 0.06 + i * 0.02)
				tw.set_parallel(false)
			tw.tween_callback(ghost.queue_free)
