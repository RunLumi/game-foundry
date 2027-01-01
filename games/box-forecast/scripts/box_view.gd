extends Control
## The red box: the painted sky in its open lid, two rails of enamel plates and the well for the dice. main.gd decides
## what happens; this file only shows it. The state is right at once, the pictures follow.

signal plate_pressed(n: int)
signal dial_pressed

const Pictures = preload("res://scripts/pictures.gd")
const Rules = preload("res://scripts/rules.gd")
const Box = preload("res://scripts/box.gd")
const Dice = preload("res://scripts/dice.gd")
const Look = preload("res://scripts/kit/skin.gd")

const EDGE := 10.0  # from the box to the screen
const RIM := 11.0  # the red wood
const WIDEST := 560.0
const SKY_LEAST := 96.0
const WELL_LEAST := 82.0
const SEA := 0.80
const FALL_TIME := 0.24
const ROLL_TIME := 0.62
const COARSE := 1.5  # one painted pixel for so many of the screen, each way
const BEAT := 0.05  # seconds between two pictures of the sea when nothing else moves

var pal: Dictionary = {}
var f_num: Font
var still := true
var size_of_box := 9
var up := 0
var picked := 0
var fits := 0  # the plates that stay bright
var waiting := false
var ringed := 0
var refused := 0  # the plate that shakes its head
var dial_value := 0.0
var exact := false
var storm := 0.4
var shut := false
var dice: Array[int] = []
var rolls: Array = []  # known rolls
var turn := 0
var buttons := {}
var fall := {}  # plate -> how far it has fallen, 0..1
var _pane: TextureRect  # the sky is painted small and seldom: clouds are slow, and a phone stays cool
var _easel: SubViewport
var _sky: Sprite2D
var _due := 0.0  # seconds since the last picture of the sea
var _front: Control
var _dial: Button
var _well: Control
var _clock := 0.0
var _roll := 1.0  # 0..1 while the dice tumble
var _shake := 0.0
var _flags := 0.0
var _tween: Tween
var _weather: Tween


func _ready() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	_pane = TextureRect.new()
	_pane.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pane.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_easel = SubViewport.new()
	_easel.disable_3d = true
	_easel.gui_disable_input = true
	_easel.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_easel)
	_pane.texture = _easel.get_texture()
	_sky = Sprite2D.new()  # one white pixel as large as the picture; the shader paints on it
	var dot := Image.create(1, 1, false, Image.FORMAT_RGB8)
	dot.fill(Color.WHITE)
	_sky.texture = ImageTexture.create_from_image(dot)
	_sky.centered = false
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sky.gdshader")
	m.set_shader_parameter("night", pal["night"])
	m.set_shader_parameter("sea_level", SEA)
	_sky.material = m
	_easel.add_child(_sky)
	add_child(_pane)
	_front = Control.new()
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_front.draw.connect(_draw_front)
	add_child(_front)
	for n in range(1, 13):
		var b := _hidden_button()
		b.name = "Plate_%d" % n
		b.pressed.connect(func() -> void: plate_pressed.emit(n))
		buttons[n] = b
	_dial = _hidden_button()
	_dial.name = "Dial"
	_dial.pressed.connect(func() -> void: dial_pressed.emit())
	_well = Control.new()  # says the dice or the known rolls aloud
	_well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_well.focus_mode = Control.FOCUS_ACCESSIBILITY
	add_child(_well)
	_well.name = "Well"
	resized.connect(_place)
	_place()


func _hidden_button() -> Button:
	var b := Button.new()
	for k in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", Look.focus_ring(pal["glow"], 10))
	add_child(b)
	return b


func _process(delta: float) -> void:
	if still or not is_visible_in_tree():
		return
	_clock += delta
	_due += delta
	if (_tween != null and _tween.is_running()) or _shake != 0.0:
		_front.queue_redraw()
	if _due >= BEAT:
		_due = 0.0
		(_sky.material as ShaderMaterial).set_shader_parameter("clock", _clock)
		_easel.render_target_update_mode = SubViewport.UPDATE_ONCE
		_front.queue_redraw()  # the boat


# ── places ──────────────────────────────────────────────────────────────────
func columns() -> int:
	return 6 if size_of_box == 12 else 5


func frame() -> Rect2:
	var w := minf(size.x - 2.0 * EDGE, WIDEST)
	return Rect2((size.x - w) / 2.0, 2, w, size.y - 6)


func _cell() -> Vector2:
	var f := frame()
	var w := (f.size.x - 2.0 * RIM - 10.0) / columns()
	var room := f.size.y - 4.0 * RIM - SKY_LEAST - WELL_LEAST - 8.0
	w = minf(w, room / 2.0 / 1.27)
	return Vector2(w, w * 1.27)


func plates_rect() -> Rect2:
	var c := _cell()
	var f := frame()
	var tall := c.y * 2.0 + 8.0
	return Rect2(f.position.x + RIM, sky_rect().end.y + 2.0 * RIM, f.size.x - 2.0 * RIM, tall)


func sky_rect() -> Rect2:
	var f := frame()
	var spare := maxf(0.0, f.size.y - 4.0 * RIM - 8.0 - _cell().y * 2.0 - SKY_LEAST - WELL_LEAST)
	var well := WELL_LEAST + minf(spare * 0.36, 70.0)
	return Rect2(f.position + Vector2(RIM, RIM), Vector2(f.size.x - 2.0 * RIM, f.size.y - 4.0 * RIM - 8.0 - _cell().y * 2.0 - well))


func well_rect() -> Rect2:
	var p := plates_rect()
	return Rect2(p.position.x, p.end.y, p.size.x, frame().end.y - RIM - p.end.y)


func plate_rect(n: int) -> Rect2:
	var c := _cell()
	var p := plates_rect()
	var cols := columns()
	var row := (n - 1) / cols
	var in_row := cols if row == 0 else size_of_box - cols
	var x := p.get_center().x - in_row * c.x / 2.0 + ((n - 1) % cols) * c.x
	return Rect2(x, p.position.y + 4.0 + row * c.y, c.x, c.y)


func dial_centre() -> Vector2:
	var s := sky_rect()
	return s.position + Vector2(minf(56.0, s.size.x * 0.17), minf(s.size.y * 0.46, 76.0))


func dial_radius() -> float:
	return clampf(sky_rect().size.y * 0.30, 30.0, 46.0)


func _place() -> void:
	if _sky == null or size.x < 50.0 or size.y < 50.0:
		return
	var s := sky_rect()
	_pane.position = s.position
	_pane.size = s.size
	var fine := maxf(1.0, get_viewport().get_stretch_transform().get_scale().x / COARSE)
	_easel.size = Vector2i((s.size * fine).ceil())
	_sky.scale = Vector2(_easel.size)
	_easel.render_target_update_mode = SubViewport.UPDATE_ONCE
	(_sky.material as ShaderMaterial).set_shader_parameter("area", s.size)
	for n in buttons:
		var b: Button = buttons[n]
		b.visible = n <= size_of_box
		if b.visible:
			var r := plate_rect(n)
			b.position = r.position
			b.size = r.size
	var d := dial_radius() + 4.0
	_dial.position = dial_centre() - Vector2(d, d)
	_dial.size = Vector2(d, d) * 2.0
	var w := well_rect()
	_well.position = w.position
	_well.size = w.size
	queue_redraw()
	_front.queue_redraw()


# ── what is shown ───────────────────────────────────────────────────────────
func _read(h) -> void:
	size_of_box = h.box["size"]
	up = h.up
	picked = h.picked
	fits = h.lit()
	waiting = Box.waiting(h.box)
	ringed = h.ring()
	rolls = h.box["rolls"]
	turn = h.box["turns"].size() - 1
	exact = h.over or h.mode == "known"
	shut = h.over and h.up == 0
	dice = []
	if (waiting or shut) and rolls.is_empty():
		dice = Dice.pair(h.box["seed"], turn)
		if int(h.box["turns"][-1][0]) == 1:
			dice = [dice[0]] as Array[int]


func name_all(h) -> void:
	for n in buttons:
		buttons[n].accessibility_name = h.Words.plate(h, n)
	_dial.accessibility_name = h.Words.dial(h)
	_well.accessibility_name = h.Words.well(h)


## 0 is fair weather. The forecast of a fresh box is a changing sky; twice as much is a storm.
static func weather(h) -> float:
	var full: float = Rules.forecast(h.box["size"], Rules.full(h.box["size"]))
	if h.mode == "known":
		full = Rules.points(Rules.full(h.box["size"])) * 0.5
		return 0.75 if h.over and h.up > 0 else clampf(h.forecast() / full * 0.30, 0.0, 0.6)
	return clampf(h.forecast() / full * 0.42, 0.0, 1.0)


## Everything as it is, at once; `fresh` stands the plates up again one after another.
func show_now(h, fresh: bool = false) -> void:
	_stop()
	_read(h)
	for n in range(1, 13):
		fall[n] = 0.0 if up & Rules.bit(n) else 1.0
	_roll = 1.0
	_flags = 1.0 if shut else 0.0
	_place()
	_sky_to(h, fresh)
	if fresh and not still:
		h.motion.pop(self, 0.25)


## Only the choice has changed.
func show_marks(h) -> void:
	_read(h)
	_front.queue_redraw()


## Plates fall, dice tumble, the sky turns.
func play(h) -> void:
	_stop()
	_read(h)
	if still:
		show_now(h)
		return
	_tween = create_tween()
	_tween.tween_interval(0.01)
	for n in range(1, size_of_box + 1):
		if not up & Rules.bit(n) and fall.get(n, 0.0) < 1.0:
			_tween.parallel().tween_method(func(x: float) -> void:
				fall[n] = x, 0.0, 1.0, FALL_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	if waiting:
		_roll = 0.0
		_tween.parallel().tween_property(self, "_roll", 1.0, ROLL_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	if shut:
		_tween.tween_property(self, "_flags", 1.0, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		h.motion.celebrate(h.fx_layer, global_position + sky_rect().get_center(), [pal["glow"], Color("#FBF1D8"), pal["box"]])
	_sky_to(h, true)


func refuse(n: int) -> void:
	refused = n
	if still:
		return
	var t := create_tween()
	t.tween_method(func(x: float) -> void: _shake = sin(x * 22.0) * 4.0 * (1.0 - x), 0.0, 1.0, 0.3)


func _stop() -> void:
	for t in [_tween, _weather]:
		if t != null and t.is_valid():
			t.kill()
	_shake = 0.0


func _sky_to(h, slowly: bool) -> void:
	var to := weather(h)
	var value: float = h.forecast()
	if still or not slowly:
		_set_weather(to)
		dial_value = value
	else:
		_weather = create_tween().set_parallel()
		_weather.tween_method(_set_weather, storm, to, 1.1).set_trans(Tween.TRANS_SINE)
		_weather.tween_property(self, "dial_value", value, 0.8).set_trans(Tween.TRANS_SINE)
	_front.queue_redraw()


func _set_weather(x: float) -> void:
	storm = x
	(_sky.material as ShaderMaterial).set_shader_parameter("storm", x)
	_easel.render_target_update_mode = SubViewport.UPDATE_ONCE


# ── drawing: behind the sky ─────────────────────────────────────────────────
func _slab(r: Rect2, c: Color, radius: int, top: Color = Color(0, 0, 0, 0)) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	if top.a > 0.0:
		s.border_color = top
		s.border_width_top = 2
		s.border_blend = true
	draw_style_box(s, r)


func _draw() -> void:
	if pal.is_empty() or size.x < 50.0:
		return
	var f := frame()
	var s := sky_rect()
	var p := plates_rect()
	var red: Color = pal["box"]
	var dark: Color = pal["box_dark"]
	for k in 5:  # the shadow on the quay
		_slab(Rect2(f.position + Vector2(-k, 3 + k), f.size + Vector2(2 * k, 0)), Color(0.02, 0.06, 0.09, 0.07), 16)
	# the lid
	var lid := Rect2(f.position, Vector2(f.size.x, s.size.y + 2.0 * RIM))
	_slab(Rect2(lid.position, lid.size + Vector2(0, 2)), dark, 14)
	_slab(Rect2(lid.position, lid.size - Vector2(0, 2)), red, 14, red.lightened(0.35))
	_slab(s.grow(2.0), dark, 5)
	# the body
	var body := Rect2(f.position.x, p.position.y - RIM, f.size.x, f.end.y - p.position.y + RIM)
	_slab(body, dark, 14)
	_slab(Rect2(body.position, body.size - Vector2(0, 5)), red, 14, red.lightened(0.35))
	_slab(Rect2(p.position, Vector2(p.size.x, body.end.y - RIM - p.position.y)), pal["well"], 7)
	# the rails the plates stand on
	var c := _cell()
	for row in 2:
		var y := p.position.y + 4.0 + (row + 1) * c.y - 5.0
		draw_rect(Rect2(p.position.x, y, p.size.x, 6), red.darkened(0.25))
		draw_rect(Rect2(p.position.x, y, p.size.x, 1.5), red.lightened(0.15))
	# light falls into the well from above
	var w := well_rect()
	for k in 6:
		draw_rect(Rect2(w.position.x, w.position.y + k * 3.0, w.size.x, 3.0), Color(0, 0, 0, 0.16 - k * 0.026))
	# hinges
	for x in [0.2, 0.8]:
		var at := Vector2(f.position.x + f.size.x * x, lid.end.y - 1.0)
		_slab(Rect2(at - Vector2(19, 7), Vector2(38, 15)), Color("#7C5A22"), 4)
		_slab(Rect2(at - Vector2(19, 7), Vector2(38, 13)), Color("#D9AE59"), 4, Color("#F6DC9C"))
		for dx in [-12, 12]:
			draw_circle(at + Vector2(dx, 0), 2.2, Color("#7C5A22"), true, -1.0, true)


# ── drawing: in front ───────────────────────────────────────────────────────
func _draw_front() -> void:
	if pal.is_empty() or size.x < 50.0:
		return
	_boat()
	if _flags > 0.0:
		_bunting()
	_draw_dial()
	for n in range(1, size_of_box + 1):
		_plate(n)
	if rolls.is_empty():
		_dice()
	else:
		_slips()


## A small sailing boat on the painted sea. In good weather it sails towards the sun; in bad weather it is thrown about.
func _boat() -> void:
	var s := sky_rect()
	var k := clampf(s.size.y / 120.0, 0.8, 1.7)
	var x := s.position.x + s.size.x * (0.50 + 0.09 * sin(_clock * 0.07))
	var swell := lerpf(1.0, 4.2, storm) * k
	var at := Vector2(x, s.position.y + s.size.y * SEA + 3.0 * k + sin(_clock * 1.3) * swell * 0.6)
	_front.draw_set_transform(at, sin(_clock * 1.1 + 0.6) * lerpf(0.03, 0.22, storm) + storm * 0.10, Vector2(k, k))
	var night := float(pal["night"])
	var cloth := Color("#FFF6E0").lerp(Color("#8F97BD"), night * 0.8).lerp(Color("#9AA6AD"), storm * 0.5)
	var hull := Color("#C8321F").lerp(Color("#5A2340"), night * 0.7).darkened(storm * 0.25)
	_front.draw_line(Vector2(0, -3), Vector2(0, -25), Color("#3A2A20"), 1.3, true)
	var reef := lerpf(1.0, 0.55, smoothstep(0.45, 0.9, storm))  # less sail in a storm
	_front.draw_colored_polygon(PackedVector2Array([Vector2(1.4, -5), Vector2(1.4, -5 - 19 * reef), Vector2(13 * reef + 1, -6)]), cloth)
	_front.draw_colored_polygon(PackedVector2Array([Vector2(-1.4, -6), Vector2(-1.4, -6 - 15 * reef), Vector2(-9 * reef - 1, -6)]), cloth.darkened(0.12))
	_front.draw_colored_polygon(PackedVector2Array([Vector2(-12, -4), Vector2(13, -4), Vector2(9, 3), Vector2(-9, 3)]), hull)
	_front.draw_line(Vector2(-12, -4), Vector2(13, -4), cloth, 1.2, true)
	_front.draw_set_transform(Vector2.ZERO)


## Signal flags along the lid when the box is shut.
func _bunting() -> void:
	var s := sky_rect()
	var colours := [Color("#FFC21F"), Color("#FFFDF6"), Color("#C8321F"), Color("#14466B")]
	var count := 11
	var last := s.position + Vector2(0, 3)
	for i in range(1, count + 1):
		var t := float(i) / count
		var next := s.position + Vector2(s.size.x * t, 3.0 + 4.0 * 15.0 * t * (1.0 - t) * minf(_flags, 1.2))
		_front.draw_line(last, next, Color("#12283F"), 1.2, true)
		var grow := clampf(_flags * 1.6 - t * 0.6, 0.0, 1.1)
		if grow > 0.05:
			var mid := (last + next) / 2.0
			var half := s.size.x / count * 0.36
			var sway := sin(_clock * 2.0 + i) * 1.5
			_front.draw_colored_polygon(PackedVector2Array([mid + Vector2(-half, 0), mid + Vector2(half, 0), mid + Vector2(sway, 17.0 * grow)]), colours[i % 4])
		last = next


## A brass weather glass: the needle from fair to storm, and the number of points that will stay up.
func _draw_dial() -> void:
	var c := dial_centre()
	var r := dial_radius()
	_front.draw_circle(c + Vector2(0, 2.5), r + 2.0, Color(0.03, 0.07, 0.10, 0.35), true, -1.0, true)
	_front.draw_circle(c, r + 1.0, Color("#8A6425"), true, -1.0, true)
	_front.draw_circle(c, r, Color("#DDB25C"), true, -1.0, true)
	_front.draw_arc(c, r - 1.5, PI * 1.05, PI * 1.75, 24, Color("#FBE9B8"), 1.8, true)
	_front.draw_circle(c, r - 4.5, Color("#8A6425"), true, -1.0, true)
	_front.draw_circle(c, r - 5.5, Color("#FFFBEF"), true, -1.0, true)
	var from := PI * 0.80
	var to := PI * 2.20
	var ring := r - 9.5
	for k in 14:  # from clear blue to dark grey, each step a little thicker
		var a := lerpf(from, to, k / 14.0)
		_front.draw_arc(c, ring, a + 0.02, a + (to - from) / 14.0 - 0.02, 4, Color("#3F9BD0").lerp(Color("#27333F"), k / 13.0), 2.0 + k * 0.28, true)
	var tip := Vector2.from_angle(lerpf(from, to, storm))
	var across := tip.orthogonal()
	_front.draw_colored_polygon(PackedVector2Array([c + tip * (r - 5.0), c + tip * (r - 16.0) + across * 4.5, c + tip * (r - 16.0) - across * 4.5]), Color("#C8321F"))
	var text := str(roundi(dial_value))
	var px := int(r * (0.80 if text.length() < 3 else 0.6))
	var w := f_num.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	_front.draw_string(f_num, c + Vector2(-w / 2.0, px * 0.34), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("#12283F"))
	# what is counted: a plate that stands
	var m := c + Vector2(0, r * 0.62)
	_front.draw_rect(Rect2(m - Vector2(3.6, 4.6), Vector2(7.2, 9.2)), Color("#12283F"), false, 1.6)
	_front.draw_line(m - Vector2(5.5, -5.6), m + Vector2(5.5, 5.6), Color("#12283F"), 1.6, true)


func _plate(n: int) -> void:
	var bit := Rules.bit(n)
	var r := plate_rect(n)
	# the sheet has a little air round each plate
	var at := Rect2(r.position + Vector2(r.size.x * 0.01, -r.size.y * 0.03), Vector2(r.size.x * 0.98, r.size.x * 0.98 * Pictures.PLATE.y / Pictures.PLATE.x))
	var gone: float = fall.get(n, 0.0)
	if gone > 0.0:
		var row := Pictures.falling(gone)
		Pictures.plate(_front, n, row, at, Color.WHITE.lerp(Color(0.50, 0.40, 0.42), gone))
		return
	var tint := Color.WHITE
	if waiting and fits != 0 and not bit & (fits | picked):  # when nothing fits the box is over, and what stands counts
		tint = Color(0.70, 0.66, 0.68)
	if pal["night"] > 0.0:
		tint *= Color(0.93, 0.91, 0.95)
	if n == refused and _shake != 0.0:
		at.position.x += _shake
	if bit & picked:
		at.position.y -= 3.0
		Pictures.plate(_front, n, Pictures.CHOSEN, at, tint)
		var t := Vector2(at.end.x - at.size.x * 0.20, at.position.y + at.size.y * 0.15)  # a tick, not the colour alone
		_front.draw_circle(t, 8.5, Color("#12283F"), true, -1.0, true)
		_front.draw_polyline(PackedVector2Array([t + Vector2(-4, 0), t + Vector2(-1, 3.4), t + Vector2(4.4, -3.4)]), Color.WHITE, 2.0, true)
	else:
		Pictures.plate(_front, n, Pictures.STANDING, at, tint)
	if bit & ringed:
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.border_color = Color("#FFC21F")
		ring.set_border_width_all(5)
		ring.set_corner_radius_all(11)
		_front.draw_style_box(ring, r.grow(-1.0))
		ring.border_color = Color("#12283F")
		ring.set_border_width_all(2)
		_front.draw_style_box(ring, r.grow(-3.5))


func _dice() -> void:
	var w := well_rect()
	var tall := clampf(w.size.y - 10.0, 56.0, minf(112.0, w.size.x * 0.28))
	if dice.is_empty():
		for k in 2:  # before the first roll: two dice at rest
			var at_rest := _die_rect(w, k, 2, tall)
			_shadow(at_rest, 0.0)
			Pictures.die(_front, [6, 1][k], k, at_rest)
		return
	var moving := _roll < 1.0
	for k in dice.size():
		var r := _die_rect(w, k, dice.size(), tall)
		if moving:
			var back := 1.0 - _roll
			var hop := absf(sin(_roll * PI * 2.5)) * back * tall * 0.55
			r.position += Vector2(back * (w.size.x * 0.45 + k * 24.0), -hop)
			_shadow(r, hop)
			if _roll < 0.78:
				Pictures.die(_front, posmod(int(_roll * 17.0) + k * 2, 6) + 1, 2, r)
				continue
		_shadow(r, 0.0)
		Pictures.die(_front, dice[k], k, r)
	if dice.size() == 2 and not moving:  # the total, so that nobody has to add up
		var text := str(dice[0] + dice[1])
		var px := int(tall * 0.62)
		var wide := f_num.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var at := Vector2(w.end.x - w.size.x * 0.145, w.get_center().y)
		_front.draw_string(f_num, at + Vector2(-wide / 2.0, px * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("#FFF1D6"))
		for y in [-3.5, 3.5]:
			_front.draw_line(Vector2(w.end.x - w.size.x * 0.30 - 8.0, at.y + y), Vector2(w.end.x - w.size.x * 0.30 + 8.0, at.y + y), Color("#FFF1D6"), 3.0, true)


func _die_rect(w: Rect2, k: int, count: int, tall: float) -> Rect2:
	var mid := w.get_center().x - (w.size.x * 0.16 if count == 2 and not dice.is_empty() else 0.0)
	var x := mid + (k - (count - 1) / 2.0) * tall * 1.06
	return Rect2(Vector2(x - tall / 2.0, w.get_center().y - tall / 2.0), Vector2(tall, tall))


func _shadow(r: Rect2, height: float) -> void:
	var a := 0.34 - minf(0.22, height * 0.006)
	for k in 3:
		_front.draw_set_transform(Vector2(r.get_center().x + 2.0, r.end.y - r.size.y * 0.16 + height), 0.0, Vector2(1.0, 0.34))
		_front.draw_circle(Vector2.ZERO, r.size.x * (0.44 - k * 0.07), Color(0, 0, 0, a / 2.4), true, -1.0, true)
	_front.draw_set_transform(Vector2.ZERO)


## Known rolls as paper slips: past ones ticked, this one large, the rest still to come.
func _slips() -> void:
	var w := well_rect()
	var n := rolls.size()
	var gap := 4.0
	var wide := minf(46.0, (w.size.x - 12.0 - gap * n - 14.0) / n)
	var x := w.get_center().x - (n * wide + (n - 1) * gap + 14.0) / 2.0
	for i in n:
		var now := i == turn and waiting
		var past := i < turn or shut
		var r := Rect2(x, w.get_center().y - 22.0, wide + (14.0 if now else 0.0), 44.0)
		if now:
			r = r.grow_individual(0, 9, 0, 9)
		x = r.end.x + gap
		var s := StyleBoxFlat.new()
		s.bg_color = pal["glow"] if now else (Color("#8F6F5C") if past else Color("#FFF8E8"))
		s.set_corner_radius_all(5)
		s.shadow_color = Color(0, 0, 0, 0.3)
		s.shadow_size = 2
		s.shadow_offset = Vector2(0, 2)
		_front.draw_style_box(s, r)
		if past:
			var c := r.get_center()
			_front.draw_polyline(PackedVector2Array([c + Vector2(-7, 0), c + Vector2(-2, 6), c + Vector2(8, -6)]), Color("#2A120C"), 3.0, true)
			continue
		var text := str(int(rolls[i]))
		var px := 34 if now else 22
		while px > 16 and f_num.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > r.size.x - 4.0:
			px -= 1
		var tw := f_num.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		_front.draw_string(f_num, r.get_center() + Vector2(-tw / 2.0, px * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("#12283F"))
