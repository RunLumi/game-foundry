extends SceneTree
## Draws both App Store banners from this game's own figures (figures.py), cards, rug and landscape.
## Usage, in a window: Godot --rendering-method mobile --path games/prop-and-cop --script <this file> -- <this folder>
## Writes header-3840x1646.png and search-3840x2560.png.

const Cards = preload("res://scripts/cards.gd")
const Palette = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")

const NAVY := Palette.NAVY
const CREAM := Color("#F6EBD2")
const RED := Color("#8A1C2D")
const RED_DARK := Color("#6B1322")
const GOLD := Palette.GOLD

var folder := ""
var font: Font
var _kept := {}  # a texture must outlive the drawing


func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_run.call_deferred()


func _run() -> void:
	font = Look.font("res://fonts/Commissioner-Variable.ttf", 800)
	await _picture(Vector2i(3840, 1646), _header, "header-3840x1646.png")
	await _picture(Vector2i(3840, 2560), _search, "search-3840x2560.png")
	quit()


func _picture(size_: Vector2i, paint: Callable, file: String) -> void:
	var vp := SubViewport.new()
	vp.size = size_
	vp.msaa_2d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var c := Control.new()
	c.size = size_
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	c.draw.connect(func() -> void: paint.call(c, Vector2(size_)))
	vp.add_child(c)
	for _k in 5:
		await process_frame
	RenderingServer.force_draw()
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(folder + "/" + file)
	vp.queue_free()


func _figure(name: String) -> ImageTexture:
	if _kept.has(name):
		return _kept[name]
	var img := Image.load_from_file(folder + "/figures/" + name + ".png")
	img.generate_mipmaps()
	_kept[name] = ImageTexture.create_from_image(img)
	return _kept[name]


static func _box(c: Control, r: Rect2, fill: Color, edge: Color, wide: int, corner: int) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(wide)
	s.set_corner_radius_all(corner)
	s.corner_detail = 16
	c.draw_style_box(s, r)


static func _hills(c: Control, r: Rect2, base: float, tall: float, long: float, at: float, tint: Color) -> void:
	var pts := PackedVector2Array([Vector2(r.position.x, r.end.y)])
	var x := r.position.x
	while x <= r.end.x:
		var u := x / long + at
		pts.append(Vector2(x, minf(r.end.y - 2.0, r.position.y + r.size.y * (base - tall * (0.5 + 0.30 * sin(u) + 0.2 * sin(u * 0.43 + at))))))
		x += 12.0
	pts.append(Vector2(r.end.x + 0.5, pts[-1].y))
	pts.append(Vector2(r.end.x + 0.5, r.end.y))
	c.draw_colored_polygon(pts, tint)


static func _land(c: Control, r: Rect2, sun: Vector2, sun_r: float, poles: Array) -> void:
	c.draw_rect(r, Color("#F2C07E"))
	c.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.34), Vector2(r.size.x, r.size.y * 0.66)), Color("#F8D9A4"))
	c.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.52), Vector2(r.size.x, r.size.y * 0.48)), Color("#FBE9C4"))
	if sun_r > 0.0:
		c.draw_circle(sun, sun_r, Color("#FFF6DC"), true, -1.0, true)
	_hills(c, r, 0.86, 0.36, 330.0, 1.1, Color("#8FA79A"))
	_hills(c, r, 0.98, 0.32, 260.0, 3.9, Color("#4F7F62"))
	_hills(c, r, 1.04, 0.20, 420.0, 0.4, Color("#244B3B"))
	for x in poles:
		c.draw_line(Vector2(x, r.position.y + r.size.y * 0.16), Vector2(x, r.end.y), Color("#16302A"), 13.0, true)
		for y in [0.22, 0.29]:
			c.draw_line(Vector2(x - 52, r.position.y + r.size.y * y), Vector2(x + 52, r.position.y + r.size.y * y), Color("#16302A"), 10.0, true)


static func _wires(c: Control, r: Rect2, poles: Array) -> void:
	for k in poles.size() - 1:
		for side in [-46.0, 46.0]:
			var pts := PackedVector2Array()
			for i in 33:
				var t := i / 32.0
				pts.append(Vector2(lerpf(poles[k], poles[k + 1], t) + side, r.position.y + r.size.y * (0.215 + 0.30 * t * (1.0 - t))))
			c.draw_polyline(pts, Color("#16302A"), 4.0, true)


## Four travellers at the window of their carriage, with the trick in front of them.
func _header(c: Control, size_: Vector2) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, size_), RED)
	c.draw_rect(Rect2(0, 0, size_.x, 150), Color("#3A4050"))  # the roof
	c.draw_rect(Rect2(0, 150, size_.x, 26), NAVY)
	c.draw_rect(Rect2(0, 176, size_.x, 1030), CREAM)
	c.draw_rect(Rect2(0, 1196, size_.x, 14), GOLD)
	c.draw_rect(Rect2(0, 1210, size_.x, 436), RED)
	c.draw_rect(Rect2(0, 1560, size_.x, 86), RED_DARK)
	for x in [-60, 975, 2845, 3880]:  # door posts
		c.draw_rect(Rect2(x - 7, 176, 14, 1470), Color(NAVY, 0.55))
	for x in [890, 2762]:  # brass handles
		_box(c, Rect2(x + 30, 1290, 26, 150), GOLD, NAVY, 5, 13)
	for side in [Rect2(110, 340, 720, 800), Rect2(3010, 340, 720, 800), Rect2(-900, 340, 840, 800), Rect2(3900, 340, 840, 800)]:
		_box(c, side.grow(34), NAVY, GOLD, 9, 66)
		_land(c, side, Vector2.ZERO, 0.0, [side.position.x + side.size.x * 0.34])
		_box(c, side.grow(17), Color(0, 0, 0, 0), NAVY, 34, 56)
	var w := Rect2(1040, 300, 1760, 850)
	_box(c, w.grow(38), NAVY, GOLD, 10, 74)
	_land(c, w, Vector2(1920, 640), 270.0, [1110, 2730])
	_wires(c, w, [1110, 2730])
	var who := [["rose", false], ["watch", true], ["pearls", false], ["porter", true]]
	for i in 4:
		var tex := _figure(who[i][0])
		var wide := 432.0
		var tall := wide * tex.get_height() / tex.get_width()
		var x := 1066.0 + i * 428.0
		var top: float = [470.0, 408.0, 486.0, 420.0][i]
		# Only what is above the sill: the rest is behind the side of the carriage.
		var part := minf(1.0, (w.end.y - top) / tall)
		var to := Rect2(x, top, wide, tall * part)
		if who[i][1]:
			to = Rect2(x, top, -wide, tall * part)
		c.draw_texture_rect_region(tex, to, Rect2(0, 0, tex.get_width(), tex.get_height() * part))
	_box(c, w.grow(19), Color(0, 0, 0, 0), NAVY, 38, 64)
	# The sill is the table: a rug, and the trick on it.
	var sill := Rect2(1000, 1120, 1840, 120)
	_rug(c, sill, 92.0)
	c.draw_rect(sill, NAVY, false, 8.0)
	for i in 4:
		var cw := 172.0
		if i == 2:
			_box(c, Rect2(1196.0 + i * 428.0, 922.0, cw, cw * Cards.RATIO).grow(14.0), GOLD, NAVY, 5, 30)
		Cards.draw(c, Rect2(1196.0 + i * 428.0 - cw / 2.0 + 86.0, 938.0 - (16.0 if i == 2 else 0.0), cw, cw * Cards.RATIO), [34, 32, 38, 29][i], font)


static func _rug(c: Control, r: Rect2, step: float) -> void:
	c.draw_rect(r, Color("#2C5646"))
	var k := 0
	while k * step < r.size.x:
		c.draw_rect(Rect2(r.position.x + k * step, r.position.y, minf(step * 0.34, r.size.x - k * step), r.size.y), Color("#1D3F35", 0.6))
		c.draw_rect(Rect2(r.position.x + k * step + step * 0.64, r.position.y, step * 0.035, r.size.y), Color("#D2A94A", 0.7))
		k += 1
	k = 0
	while k * step < r.size.y:
		c.draw_rect(Rect2(r.position.x, r.position.y + k * step, r.size.x, minf(step * 0.34, r.size.y - k * step)), Color("#1D3F35", 0.6))
		if k * step + step * 0.7 < r.size.y:
			c.draw_rect(Rect2(r.position.x, r.position.y + k * step + step * 0.64, r.size.x, step * 0.035), Color("#D2A94A", 0.7))
		k += 1


## A trick on the travelling rug, the window above it, tickets beside it.
func _search(c: Control, size_: Vector2) -> void:
	_rug(c, Rect2(0, 0, size_.x, size_.y), 330.0)
	var w := Rect2(0, 0, size_.x, 560)
	_land(c, w, Vector2(1920, 300), 190.0, [420, 1500, 2580, 3660])
	_wires(c, w, [-660, 420, 1500, 2580, 3660, 4740])
	c.draw_rect(Rect2(0, 560, size_.x, 30), NAVY)
	c.draw_rect(Rect2(0, 590, size_.x, 16), GOLD)
	c.draw_rect(Rect2(0, 606, size_.x, 14), NAVY)
	var cw := 500.0
	var ch := cw * Cards.RATIO
	var first := c.get_child_count() == 0
	for i in 4:
		var at := Vector2(1920.0 + (i - 1.5) * 556.0, 1290.0 - (26.0 if i == 3 else 0.0))
		c.draw_set_transform(at + Vector2(14, 22), deg_to_rad([-2.0, 1.2, -0.8, 1.6][i]))
		c.draw_rect(Rect2(Vector2(-cw, -ch) / 2.0, Vector2(cw, ch)), Color(0, 0, 0, 0.28))
		c.draw_set_transform(Vector2.ZERO)
		if first:
			_card(c, at, deg_to_rad([-2.0, 1.2, -0.8, 1.6][i]), cw, [35, 36, 37, 38][i], i == 3)
	_ticket(c, Vector2(1040, 2140), -0.13, 5, 1, RED)
	_ticket(c, Vector2(1920, 2200), 0.03, 8, 2, Color("#2C5646"))
	_ticket(c, Vector2(2800, 2140), 0.12, 0, 1, Palette.FOUR[1])


## Cards.draw sets its own transforms, so a turned card is drawn in a child of its own.
func _card(c: Control, at: Vector2, turn: float, cw: float, card: int, ring: bool) -> void:
	var n := Node2D.new()
	n.position = at
	n.rotation = turn
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	n.draw.connect(func() -> void:
		var r := Rect2(Vector2(-cw, -cw * Cards.RATIO) / 2.0, Vector2(cw, cw * Cards.RATIO))
		if ring:
			var s := StyleBoxFlat.new()
			s.bg_color = GOLD
			s.border_color = NAVY
			s.set_border_width_all(6)
			s.set_corner_radius_all(66)
			s.corner_detail = 16
			n.draw_style_box(s, r.grow(26.0))
		Cards.draw(n, r, card, font, Color.TRANSPARENT, false, false))
	c.add_child(n)


func _ticket(c: Control, at: Vector2, turn: float, tricks: int, travellers: int, band: Color) -> void:
	c.draw_set_transform(at, turn)
	var r := Rect2(-330, -180, 660, 360)
	c.draw_rect(Rect2(r.position + Vector2(14, 20), r.size), Color(0, 0, 0, 0.28))
	c.draw_rect(r, Palette.CARD)
	c.draw_rect(Rect2(r.position, Vector2(r.size.x, 44)), band)
	c.draw_rect(Rect2(r.position.x, r.end.y - 26, r.size.x, 26), band)
	c.draw_rect(r, NAVY, false, 10.0)
	var px := 230
	var w := font.get_string_size(str(tricks), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := -(w + 40.0 + 120.0 * travellers) / 2.0
	c.draw_string(font, Vector2(x, 90), str(tricks), HORIZONTAL_ALIGNMENT_LEFT, -1, px, band)
	for k in travellers:
		_traveller(c, Vector2(x + w + 92.0 + k * 122.0, -8.0), 7.6, band)
	c.draw_set_transform(Vector2.ZERO)


## ticket.gd's traveller, drawn at this size instead of enlarged, so that its edges are sharp.
static func _traveller(c: Control, at: Vector2, k: float, tint: Color) -> void:
	c.draw_circle(at + Vector2(0, -4) * k, 4.2 * k, tint)
	c.draw_rect(Rect2(at + Vector2(-6.5, -7.0) * k, Vector2(13.0, 2.0) * k), tint)
	var body := PackedVector2Array()
	for p in [Vector2(-6, 10), Vector2(-5, 3), Vector2(-2, 1), Vector2(2, 1), Vector2(5, 3), Vector2(6, 10)]:
		body.append(at + p * k)
	c.draw_colored_polygon(body, tint)
