extends Button
## A bid as an old pasteboard railway ticket: how many tricks, for one traveller or two, and its name. Also used for
## the four suits when an abundance names its trumps.

const Cards = preload("res://scripts/cards.gd")
const Palette = preload("res://scripts/palette.gd")

var bid := 0
var suit := -1  # a suit instead of a bid
var tricks := 0
var travellers := 1
var is_open := false  # played with the cards face up
var label := ""
var advised := false
var num_font: Font
var name_font: Font
var px := 17


func _init() -> void:
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(k, StyleBoxEmpty.new())


## A low ticket with a long name has its number at the left and two short lines beside it.
func is_low() -> bool:
	return size.y < 74.0 and label.contains(" ") and _wide(label) > size.x - 14.0


func _wide(text: String) -> float:
	return name_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## The name on one or two lines, never under 16 px.
func name_lines() -> PackedStringArray:
	var room := name_room()
	if not is_low() and _wide(label) <= room:
		return [label]
	var words := label.split(" ")
	for k in range(words.size() - 1, 0, -1):
		var first := " ".join(words.slice(0, k))
		if _wide(first) <= room:
			return [first, " ".join(words.slice(k))]
	return [label]


## Two lines stand closer than the font's own line, which leaves room for accents nobody uses here twice.
func line_height() -> float:
	return name_font.get_height(px) * 0.88


## Takes the larger size only when every line of the name fits at it.
func set_text_size(large: int) -> void:
	px = large
	for l in name_lines():
		if _wide(l) > name_room():
			px = 16


func name_room() -> float:
	return size.x - (28.0 if is_low() else 14.0)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var ring := Palette.GOLD if advised else Color.WHITE if has_focus(true) else Color.TRANSPARENT
	if ring.a > 0.0:
		draw_rect(r.grow(4.0), ring)
		draw_rect(r.grow(4.0), Palette.NAVY, false, 1.5)
	var down := is_pressed()
	draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.30))
	draw_rect(r, Palette.CARD.darkened(0.08) if down else Palette.CARD)
	# The band of colour every class of ticket has: solo crimson, pair green, the misères blue.
	var band: Color = Palette.DAY["rug"] if travellers == 2 else Palette.FOUR[1] if tricks == 0 and suit < 0 else Palette.DAY["main"]
	if suit >= 0:
		band = Cards.ink(suit)
	draw_rect(Rect2(0, 0, size.x, 5), band)
	draw_rect(Rect2(0, size.y - 3, size.x, 3), band)
	draw_rect(r, Palette.NAVY, false, 1.5)
	var lines := name_lines()
	if is_low():
		_low(lines, band)
		return
	var line := line_height()
	var tall := line * lines.size()
	var y := size.y - 4.0 - tall
	for k in lines.size():
		draw_string(name_font, Vector2(5, y + k * line + name_font.get_ascent(px) * 0.94), lines[k], HORIZONTAL_ALIGNMENT_CENTER, size.x - 10.0, px, Palette.NAVY)
	var mid := 5.0 + (y - 5.0) / 2.0
	if suit >= 0:
		Cards.pip(self, suit, Vector2(size.x / 2.0, mid + 1.0), minf(34.0, y - 12.0), Cards.ink(suit))
		return
	var big := int(clampf(y - 9.0, 18.0, 34.0))
	var text := str(tricks)
	var w := num_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	var extra := 16.0 * travellers + (24.0 if is_open else 0.0)
	var x := (size.x - w - 8.0 - extra) / 2.0
	draw_string(num_font, Vector2(x, mid + big * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, band)
	x += w + 8.0
	for k in travellers:
		traveller(self, Vector2(x + 7.0 + k * 16.0, mid), band)
	if is_open:
		eye(self, Vector2(x + 30.0, mid), band)


func _low(lines: PackedStringArray, band: Color) -> void:
	var line := line_height()
	var y := (size.y + 2.0 - line * lines.size()) / 2.0
	for k in lines.size():
		draw_string(name_font, Vector2(26, y + k * line + name_font.get_ascent(px) * 0.94), lines[k], HORIZONTAL_ALIGNMENT_CENTER, size.x - 28.0, px, Palette.NAVY)
	if suit >= 0:
		Cards.pip(self, suit, Vector2(14, size.y / 2.0 + 1.0), 18.0, band)
	else:
		draw_string(num_font, Vector2(2, size.y / 2.0 + 7.5), str(tricks), HORIZONTAL_ALIGNMENT_CENTER, 25.0, 18, band)


## Somebody with a hat.
static func traveller(ci: CanvasItem, c: Vector2, tint: Color) -> void:
	ci.draw_circle(c + Vector2(0, -4), 4.2, tint, true, -1.0, true)
	ci.draw_line(c + Vector2(-6.5, -6.0), c + Vector2(6.5, -6.0), tint, 2.0, true)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, 10), c + Vector2(-5, 3), c + Vector2(-2, 1), c + Vector2(2, 1), c + Vector2(5, 3), c + Vector2(6, 10)]), tint)


## Cards face up.
static func eye(ci: CanvasItem, c: Vector2, tint: Color) -> void:
	var pts := PackedVector2Array()
	for k in 13:
		var t := k / 12.0
		pts.append(c + Vector2(-9.0 + 18.0 * t, -sin(t * PI) * 6.0))
	for k in range(11, 0, -1):
		var t := k / 12.0
		pts.append(c + Vector2(-9.0 + 18.0 * t, sin(t * PI) * 6.0))
	pts.append(pts[0])
	ci.draw_polyline(pts, tint, 2.0, true)
	ci.draw_circle(c, 2.8, tint, true, -1.0, true)
