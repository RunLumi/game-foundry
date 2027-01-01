extends Control
## The travelling rug: four name plates side by side, in the order of play with the player last, and under each the
## card that seat has played. So nobody has to work out whose card is whose.

const Cards = preload("res://scripts/cards.gd")
const Palette = preload("res://scripts/palette.gd")

const GAP := 6.0
const SIDE := 10.0
const TOP := 8.0

var pal: Dictionary = {}
var name_font: Font
var num_font: Font
var px := 17
## For the seats 1, 2, 3, 0: {"name", "line", "turn", "star", "dealer", "card", "best"}; card is -1 for none.
var plates: Array = []
var shows_cards := true
var moving := -1  # which plate's card is on its way
var way := 1.0  # 0 to 1


func _init() -> void:
	clip_contents = true


func plate_height() -> float:
	return name_font.get_height(px) * 2.0 + 6.0


func plate_rect(i: int) -> Rect2:
	var w := (size.x - 2.0 * SIDE - 3.0 * GAP) / 4.0
	return Rect2(SIDE + i * (w + GAP), TOP, w, plate_height())


## Where the card of plate i lies.
func card_rect(i: int) -> Rect2:
	var p := plate_rect(i)
	var room := size.y - p.end.y - 20.0
	var w := minf(p.size.x - 4.0, room / Cards.RATIO)
	return Rect2(p.get_center().x - w / 2.0, p.end.y + 10.0 + minf(40.0, (room - w * Cards.RATIO) / 2.0), w, w * Cards.RATIO)


## The room under the plates, for the tickets.
func desk() -> Rect2:
	var gap := desk_gap()
	var top := TOP + plate_height() + gap
	return Rect2(SIDE, top, size.x - 2.0 * SIDE, size.y - top - gap)


## The tickets move closer together when two rows would otherwise be low.
func desk_gap() -> float:
	return 8.0 if size.y - TOP - plate_height() >= 128.0 else 4.0


func send(i: int, smooth: bool) -> void:
	moving = i
	way = 1.0
	if smooth:
		way = 0.0
		create_tween().tween_property(self, "way", 1.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	queue_redraw()


func _process(_d: float) -> void:
	if way < 1.0:
		queue_redraw()


func _draw() -> void:
	_rug()
	for i in plates.size():
		_plate(i)
	if not shows_cards:
		return
	for i in plates.size():
		var c: int = plates[i]["card"]
		if c < 0:
			continue
		var r := card_rect(i)
		if i == moving and way < 1.0:
			r.position += (Vector2(0, size.y * 0.55) if i == 3 else Vector2(0, -size.y * 0.35)) * (1.0 - way)
		Cards.draw(self, r, c, num_font, Palette.GOLD if plates[i]["best"] else Color.TRANSPARENT)


## Tartan: crossing bands, drawn thin over the ground colour.
func _rug() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), pal["rug"])
	var step := 74.0
	for k in range(0, int(size.x / step) + 2):
		draw_rect(Rect2(k * step - 12, 0, 24, size.y), Color(pal["rug_a"], 0.55))
		draw_rect(Rect2(k * step + 30, 0, 2, size.y), Color(pal["rug_b"], 0.55))
	for k in range(0, int(size.y / step) + 2):
		draw_rect(Rect2(0, k * step + 8, size.x, 24), Color(pal["rug_a"], 0.55))
		draw_rect(Rect2(0, k * step + 50, size.x, 2), Color(pal["rug_b"], 0.55))


func _plate(i: int) -> void:
	var p: Dictionary = plates[i]
	var r := plate_rect(i)
	var s := StyleBoxFlat.new()
	s.bg_color = pal["main"] if p["turn"] else pal["panel"]
	s.border_color = pal["ink"]
	s.set_border_width_all(2)
	s.set_corner_radius_all(4)
	draw_style_box(s, r)
	var ink: Color = pal["on_main"] if p["turn"] else pal["ink"]
	var line := name_font.get_height(px)
	_text(p["name"], Vector2(r.position.x, r.position.y + 2.0), r.size.x, ink, p["dealer"])
	_text(p["line"], Vector2(r.position.x, r.position.y + 2.0 + line), r.size.x, ink, false, p["star"])


## One centred line. Marks go before it: a small card back for the dealer, a star for who plays the contract.
func _text(text: String, at: Vector2, width: float, ink: Color, back: bool, star: bool = false) -> void:
	var mark := (14.0 if back else 0.0) + (15.0 if star else 0.0)
	var size_ := px
	var room := width - 8.0 - mark
	while size_ > 16 and name_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x > room:
		size_ -= 1
	var w := minf(room, name_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x)
	var x := at.x + (width - w - mark) / 2.0
	var mid := at.y + name_font.get_height(px) / 2.0
	if back:
		Cards.back(self, Rect2(x, mid - 7.0, 10.0, 15.0))
	if star:
		star_at(self, Vector2(x + mark - 9.0, mid), 7.0, ink)
	draw_string(name_font, Vector2(x + mark, at.y + name_font.get_ascent(px)), text, HORIZONTAL_ALIGNMENT_LEFT, room, size_, ink)


static func star_at(ci: CanvasItem, c: Vector2, r: float, tint: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		pts.append(c + Vector2.from_angle(-PI / 2.0 + k * PI / 5.0) * (r if k % 2 == 0 else r * 0.45))
	ci.draw_colored_polygon(pts, tint)
