extends Control
## Another player, shown as their tea glass in its holder: a fan of card backs, how many cards
## they hold, their berth number, and a sword (attacks) or a shield (is attacked).
const Pal = preload("res://scripts/palette.gd")
const Fonts = preload("res://scripts/fonts.gd")
const Icons = preload("res://scripts/icons.gd")
const Cards = preload("res://scripts/cards.gd")
const Words = preload("res://scripts/words.gd")
const Display = preload("res://scripts/kit/display.gd")

var seat := 1
var count := 0
var role := ""       # "sword", "shield" or ""
var gone := false    # out of the hand: the glass is empty
var fool := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_seat(s: int, cards: int, mark: String, is_out: bool, is_fool: bool) -> void:
	seat = s
	count = cards
	role = mark
	gone = is_out
	fool = is_fool
	var state := tr("out of the hand") if is_out else (tr("attacks") if mark == "sword" else (tr("is attacked") if mark == "shield" else ""))
	accessibility_name = (tr("Berth %d: %d cards") % [Words.berth(s), cards]) + ((", " + state) if state != "" else "")
	queue_redraw()


## Where everything is drawn, fitted into the width this glass was given: the fan of backs closes up first, and
## only then does everything get smaller. Keys: k (scale), cw, spread, gw, x (left edge), right (left edge of
## the count), px, m (size of the mark), count_w, total.
func metrics() -> Dictionary:
	var big: float = 1.25 if Display.large_text else 1.0
	var f := Fonts.display(600)
	var room := size.x - 4.0
	var k := 1.0
	var out := {}
	for attempt in 8:
		var h := size.y * k
		var px := int(22 * big * k)
		var cw := h * 0.42
		var gw := h * 0.56
		var m := h * 0.4
		var count_w := maxf(maxf(f.get_string_size("36", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, h * 0.38), m)
		var rest := cw + 8.0 + gw + 8.0 + count_w
		var spread := clampf((room - rest) / 5.0, cw * 0.1, cw * 0.24)
		var total := rest + spread * 5.0
		out = {"k": k, "h": h, "cw": cw, "spread": spread, "gw": gw, "px": px, "m": m, "count_w": count_w, "total": total,
			"x": (size.x - total) * 0.5, "top": size.y - h}
		if total <= room:
			break
		k *= maxf(0.8, room / total)
	return out


## Everything this glass draws, in its own coordinates (tests check it against the table's rim).
func content_rect() -> Rect2:
	var mt := metrics()
	return Rect2(mt["x"], mt["top"], mt["total"], mt["h"])


func _draw() -> void:
	var mt := metrics()
	var h: float = mt["h"]
	var top: float = mt["top"]
	var ink: Color = Pal.HC_BLACK if Display.high_contrast else Pal.INK
	var big: float = 1.25 if Display.large_text else 1.0
	var f := Fonts.display(600)
	var px: int = mt["px"]
	var gw: float = mt["gw"]
	var cw: float = mt["cw"]
	var spread: float = mt["spread"]
	var shown := mini(count, 6)
	var fan_w := cw + 5 * spread
	var x: float = mt["x"]
	# the fan of backs, left of the glass, with the berth plate on its corner
	for i in shown:
		Cards.back(self, Rect2(x + fan_w - cw - (shown - 1 - i) * spread, top + h * 0.22, cw, cw * 1.4), 0.5)
	var plate := str(Words.berth(seat))
	var ppx := int(14 * big)
	var pw := f.get_string_size(plate, HORIZONTAL_ALIGNMENT_LEFT, -1, ppx).x
	var tag := Rect2(x + fan_w - cw * 0.5 - pw * 0.5 - 5.0, top + h * 0.22 + cw * 1.4 - ppx * 0.7, pw + 10.0, ppx * 1.25)
	if tag.end.y > size.y:
		tag.position.y = size.y - tag.size.y
	var box := StyleBoxFlat.new()
	box.bg_color = Pal.RIM_LIGHT if not Display.high_contrast else Color.WHITE
	box.border_color = ink
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	draw_style_box(box, tag)
	draw_string(f, Vector2(tag.position.x + 5.0, tag.position.y + f.get_ascent(ppx) * 0.98), plate, HORIZONTAL_ALIGNMENT_LEFT, -1, ppx, ink)
	# the glass; empty when they are out
	var g := Rect2(x + fan_w + 8.0, top + h * 0.08, gw, h * 0.86)
	Icons.glass(self, g, 0.0 if gone else 0.85, ink)
	# the count, and the mark above it: both inside the count's own column
	var right := g.end.x + 8.0
	draw_string(f, Vector2(right, top + h * 0.96), str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
	if role != "":
		var m: float = mt["m"]
		var col: Color = Pal.RED if role == "sword" else Pal.GREEN_DARK
		Icons.draw(self, role, Rect2(right, top + h * 0.06, m, m), ink if Display.high_contrast else col)
