extends Control
## The carriage window: a landscape in flat colours that moves on with every trick, the number of the hand, the
## sign of the stop when a hand is over, and a luggage label with the trumps. When an open misère is played, the
## hand that lies open takes the place of the landscape.

const Cards = preload("res://scripts/cards.gd")
const Palette = preload("res://scripts/palette.gd")

## Made-up stops along a made-up line.
const STOPS := ["Abbot's Rest", "Long Suit", "Marrow Green", "Ten Elms", "Lower Trumpton", "Dealer's Halt", "Sandy Nought", "Follow Hill", "Quiet Bridge", "Nine Wells", "Oddtrick", "Journey's End"]

var pal: Dictionary = {}
var title_font: Font
var num_font: Font
var travel := 0.0  # how far the train has gone, in tricks
var hand_no := 0
var hands := 8
var stopped := false  # the sign of the stop is shown
var turned := -1  # the turned-up card, while bidding
var trumps := -2  # a suit, -1 for none, -2 while it is open
var open_hand: Array = []
var px := 17


static func stop_name(n: int) -> String:
	return STOPS[posmod(n, STOPS.size())]


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func label_width() -> float:
	return clampf(size.y * 0.72, 46.0, 62.0)


## The space around what hangs in the window.
func _edge() -> float:
	return 9.0 if size.y >= 60.0 else 5.0


func _draw() -> void:
	if size.y < 20.0:
		return
	if open_hand.is_empty():
		_landscape()
	else:
		_open()
	_number()
	if stopped and open_hand.is_empty():
		_sign()
	_label()
	# The window frame.
	draw_rect(Rect2(Vector2.ZERO, size), pal["ink"], false, 5.0)


func _hills(base: float, tall: float, speed: float, seed_: float, tint: Color) -> void:
	var pts := PackedVector2Array([Vector2(0, size.y * 1.2)])
	var x := 0.0
	while x <= size.x + 8.0:
		var u := (x + travel * speed) / 100.0
		pts.append(Vector2(x, size.y * base - size.y * tall * (0.5 + 0.28 * sin(u * 1.7 + seed_) + 0.22 * sin(u * 0.73 + seed_ * 2.0))))
		x += 8.0
	pts.append(Vector2(x - 8.0, size.y * 1.2))
	draw_colored_polygon(pts, tint)


func _landscape() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h * 0.55), pal["sky"])
	draw_rect(Rect2(0, h * 0.30, w, h * 0.7), pal["sky_low"])
	draw_circle(Vector2(w * 0.62 - travel * 0.6, h * 0.34), h * 0.17, pal["sun"], true, -1.0, true)
	_hills(0.80, 0.42, 9.0, 1.3, pal["far"])
	_hills(0.95, 0.40, 26.0, 4.1, pal["mid"])
	# Farms on the middle hills, one every 260 points.
	for k in range(-1, int(w / 260.0) + 2):
		var x := k * 260.0 + 120.0 - fposmod(travel * 26.0, 260.0)
		var y := h * 0.74
		draw_rect(Rect2(x, y - h * 0.12, h * 0.30, h * 0.14), pal["house"])
		draw_colored_polygon(PackedVector2Array([Vector2(x - 3, y - h * 0.12), Vector2(x + h * 0.15, y - h * 0.25), Vector2(x + h * 0.30 + 3, y - h * 0.12)]), pal["near"])
		draw_rect(Rect2(x + h * 0.06, y - h * 0.08, h * 0.06, h * 0.06), pal["glow"])
	_hills(1.02, 0.24, 70.0, 2.2, pal["near"])
	# Telegraph poles close to the line, and their wires.
	var step := 150.0
	var off := fposmod(travel * 110.0, step)
	for k in range(-1, int(w / step) + 3):
		var x := k * step - off + 60.0
		draw_line(Vector2(x, h * 0.16), Vector2(x, h), pal["near"], 3.0, true)
		draw_line(Vector2(x - 9, h * 0.24), Vector2(x + 9, h * 0.24), pal["near"], 2.5, true)
		for side in [-8.0, 8.0]:
			var wire := PackedVector2Array()
			for i in 9:
				var t := i / 8.0
				wire.append(Vector2(x + side + step * t, h * 0.22 + h * 0.34 * t * (1.0 - t)))
			draw_polyline(wire, Color(pal["near"], 0.8), 1.0, true)


func _plate(r: Rect2) -> void:
	draw_style_box(_box(pal["panel"], pal["ink"]), r)


static func _box(fill: Color, edge: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(2)
	s.set_corner_radius_all(4)
	return s


## "3/8": which hand of the journey this is.
func _number() -> void:
	if not open_hand.is_empty():
		return
	var text := "%d/%d" % [hand_no + 1, hands]
	var w := num_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var tall := num_font.get_height(px) + 2.0
	_plate(Rect2(9, _edge(), w + 14, tall))
	draw_string(num_font, Vector2(16, _edge() + 1.0 + num_font.get_ascent(px)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, pal["ink"])


func _sign() -> void:
	var text := stop_name(hand_no)
	var left := 16.0 + num_font.get_string_size("12/12", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 12.0
	var room := size.x - left - label_width() - 26.0
	var big := px + 7
	while big > 16 and title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > room - 20.0:
		big -= 1
	var w := title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x + 20.0
	var tall := title_font.get_height(big) + 8.0
	var at := Vector2(left + (room - w) / 2.0, minf(size.y * 0.5 - tall / 2.0, size.y - tall - 8.0))
	for x in [at.x + 12.0, at.x + w - 12.0]:
		draw_line(Vector2(x, at.y), Vector2(x, size.y), pal["ink"], 4.0)
	draw_style_box(_box(pal["main"], pal["panel"]), Rect2(at, Vector2(w, tall)))
	draw_string(title_font, at + Vector2(10, 4 + title_font.get_ascent(big)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, pal["on_main"])


## The luggage label: the turned-up card while bidding, then the trumps; crossed out when there are none.
func _label() -> void:
	var w := label_width()
	var r := Rect2(size.x - w - 9.0, _edge(), w, size.y - 2.0 * _edge())
	var cut := w * 0.2
	var pts := PackedVector2Array([r.position + Vector2(cut, 0), r.position + Vector2(w - cut, 0), r.position + Vector2(w, cut), r.end, Vector2(r.position.x, r.end.y), r.position + Vector2(0, cut)])
	draw_colored_polygon(pts, Palette.CARD)
	pts.append(pts[0])
	draw_polyline(pts, pal["ink"], 2.0, true)
	draw_circle(r.position + Vector2(w / 2.0, 6.0), 2.5, Palette.NAVY, true, -1.0, true)
	var mid := Vector2(r.get_center().x, r.get_center().y + 4.0)
	var big := minf(w * 0.62, r.size.y * 0.60)
	if turned >= 0 and r.size.y < 58.0:  # a low window: side by side
		var low: String = Cards.RANKS[turned % 13]
		var lw := num_font.get_string_size(low, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var lx := mid.x - (lw + 18.0) / 2.0
		draw_string(num_font, Vector2(lx, mid.y + 7.0), low, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Cards.ink(turned / 13))
		Cards.pip(self, turned / 13, Vector2(lx + lw + 10.0, mid.y + 0.5), 16.0, Cards.ink(turned / 13))
	elif turned >= 0:
		var text: String = Cards.RANKS[turned % 13]
		var size_ := int(clampf(r.size.y * 0.36, 17.0, 34.0))
		var pip_ := minf(w * 0.56, r.size.y * 0.36)
		var tall := size_ * 0.72 + 7.0 + pip_
		var top := mid.y + 2.0 - tall / 2.0
		var tw := num_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
		draw_string(num_font, Vector2(mid.x - tw / 2.0, top + size_ * 0.72), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, Cards.ink(turned / 13))
		Cards.pip(self, turned / 13, Vector2(mid.x, top + tall - pip_ / 2.0), pip_, Cards.ink(turned / 13))
	elif trumps >= 0:
		Cards.pip(self, trumps, mid, big, Cards.ink(trumps))
	elif trumps == -1:
		var s := big * 0.42
		for suit in 4:
			Cards.pip(self, suit, mid + Vector2((suit % 2 - 0.5) * s * 1.25, (suit / 2 - 0.5) * s * 1.25), s, Color(Cards.ink(suit), 0.55))
		draw_line(mid - Vector2(big, big) * 0.55, mid + Vector2(big, big) * 0.55, Palette.DAY["mark"], 3.5, true)
	else:
		var size_ := int(big)
		var tw := num_font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
		draw_string(num_font, mid + Vector2(-tw / 2.0, size_ * 0.36), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, size_, Palette.NAVY)


## An open misère: every card of that hand, by suit.
func _open() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), pal["panel"])
	var room := size.x - label_width() - 30.0
	var n := maxi(7, open_hand.size())
	var two := n > 9  # thirteen in one row would be too small to read
	var per := int(ceilf(n / 2.0)) if two else n
	var cell := room / per
	var tall := (size.y - 12.0) / (2.0 if two else 1.0)
	var text_px := int(clampf(minf(tall * 0.62, cell * 0.62), 16.0, 24.0))
	for i in open_hand.size():
		var at := Vector2(12.0 + (i % per) * cell, 6.0 + (i / per) * tall)
		var c: int = open_hand[i]
		var tint := Cards.ink(c / 13)
		var r := Rect2(at + Vector2(1, 1), Vector2(cell - 2.0, tall - 2.0))
		draw_style_box(_box(Palette.CARD, Color(Palette.CARD_EDGE, 0.8)), r)
		var s := float(text_px) * 0.78
		var tw := num_font.get_string_size(Cards.RANKS[c % 13], HORIZONTAL_ALIGNMENT_LEFT, -1, text_px).x
		var x := r.get_center().x - (tw + s) / 2.0
		draw_string(num_font, Vector2(x, r.get_center().y + text_px * 0.36), Cards.RANKS[c % 13], HORIZONTAL_ALIGNMENT_LEFT, -1, text_px, tint)
		Cards.pip(self, c / 13, Vector2(x + tw + s * 0.5, r.get_center().y), s * 0.95, tint)
