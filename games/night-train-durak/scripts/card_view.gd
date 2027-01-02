extends Button
## One card on the screen: a real button (touch, focus, accessibility name) whose picture is
## drawn by cards.gd at exactly the size it has.
const Cards = preload("res://scripts/cards.gd")
const Pal = preload("res://scripts/palette.gd")
const Words = preload("res://scripts/words.gd")
const Look = preload("res://scripts/kit/skin.gd")

var card := -1
var face_up := true
var four := false
var dimmed := false
var glow := false
var picked := false
var tilt := 0.0


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(state, empty)
	add_theme_stylebox_override("focus", Look.focus_ring(Pal.LAMP, 6))
	custom_minimum_size = Vector2(44, 44)


func show_card(value: int, up: bool = true) -> void:
	if card == value and face_up == up:
		return
	card = value
	face_up = up
	accessibility_name = Words.card_name(card) if up else tr("Card")
	queue_redraw()


func rename() -> void:
	accessibility_name = Words.card_name(card) if face_up and card >= 0 else tr("Card")


func set_look(is_dimmed: bool, is_glow: bool, is_picked: bool, is_four: bool) -> void:
	if dimmed == is_dimmed and glow == is_glow and picked == is_picked and four == is_four:
		return
	dimmed = is_dimmed
	glow = is_glow
	picked = is_picked
	four = is_four
	queue_redraw()


func _draw() -> void:
	if card < 0:
		return
	var r := Rect2(Vector2.ZERO, size)
	var base := Transform2D.IDENTITY
	if tilt != 0.0:
		base = Transform2D(tilt, size * 0.5)
		draw_set_transform_matrix(base)
		r.position = -size * 0.5
	if glow or picked:
		var halo := StyleBoxFlat.new()
		halo.bg_color = Color(Pal.LAMP, 0.0)
		halo.draw_center = false
		halo.border_color = Pal.LAMP if glow else Pal.GREEN
		halo.set_border_width_all(3)
		halo.set_corner_radius_all(int(size.x * 0.11))
		halo.anti_aliasing = true
		draw_style_box(halo, r.grow(3.0))
	if face_up:
		Cards.face(self, r, card, four, 1.5, base)
	else:
		Cards.back(self, r, 1.5)
	if dimmed:
		var veil := StyleBoxFlat.new()
		veil.bg_color = Color(Pal.INK, 0.3)
		veil.set_corner_radius_all(int(maxf(3.0, size.x * 0.085)))
		draw_style_box(veil, r)
	if tilt != 0.0:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
