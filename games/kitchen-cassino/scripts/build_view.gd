extends Button
## A build on the table: its cards stepped so every index shows, clipped with a clothes peg
## that carries the number. Yours stands upright over "You"; the computer's hangs with its
## name. A doubled build has a second peg at the foot.

const Tokens = preload("res://scripts/theme.gd")
const CardArt = preload("res://scripts/card_art.gd")
const Paint = preload("res://scripts/paint.gd")
const Peg = preload("res://scripts/peg.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")

const OVER := 12.0
const TAG := 22.0

var build := {}
var card_size := Vector2(56, 80)
var four := false
var mine := true
var owner_tag := ""
var chosen := false:
	set(v):
		chosen = v
		queue_redraw()


static func step(count: int, cw: float) -> float:
	var base := cw * 0.34
	return base if count <= 5 else base * 4.0 / (count - 1)


static func size_for(count: int, card: Vector2) -> Vector2:
	return Vector2(card.x + step(count, card.x) * maxi(count - 1, 0), OVER + card.y + TAG)


func setup(b: Dictionary, card: Vector2, four_colour: bool, level: int) -> void:
	build = b
	card_size = card
	four = four_colour
	mine = int(b["owner"]) == 0
	owner_tag = I18n.t("You") if mine else Words.tag(level)
	var marks := {"v": Words.num(int(b["value"])), "name": Words.opponent(level)}
	Tokens.bare(self, I18n.t("Your build of {v}").format(marks) if mine else I18n.t("{name}'s build of {v}").format(marks))
	var names := PackedStringArray()
	for c in b["cards"]:
		names.append(Words.card_name(int(c)))
	accessibility_description = ", ".join(names)
	custom_minimum_size = size_for((b["cards"] as Array).size(), card)
	size = custom_minimum_size
	queue_redraw()


func peg_size() -> Vector2:
	return Vector2(clampf(card_size.x * 0.48, 28.0, 40.0), clampf(card_size.y * 0.7, 52.0, 84.0))


func _draw() -> void:
	var cards: Array = build["cards"]
	var dx := step(cards.size(), card_size.x)
	var stack := Rect2(0, OVER, size.x, card_size.y)
	if chosen:
		CardArt.glow(self, stack, CardArt.radius(card_size))
	for i in cards.size():
		CardArt.draw_face(self, Rect2(Vector2(i * dx, OVER), card_size), int(cards[i]), four, 2.0)
	var peg := peg_size()
	Peg.draw(self, Rect2(Vector2(size.x - peg.x - 1.0, 0.0), peg), mine, int(build["value"]))
	if bool(build.get("multiple", false)):
		var small := peg * 0.66
		Peg.draw(self, Rect2(Vector2(2.0, OVER + card_size.y - small.y + 4.0), small), mine, 0)
	# The tag: a strip of paper with the owner, and a mark that points the way the peg does.
	var font := Tokens.bold_font()
	var px := Tokens.px(16)
	var ink := Tokens.ENAMEL_RED if mine else Tokens.ENAMEL_BLUE
	var text_w := font.get_string_size(owner_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var w := minf(text_w + 26.0, maxf(size.x, card_size.x * 1.25))
	var strip := Rect2(Vector2((size.x - w) / 2.0, OVER + card_size.y + 3.0), Vector2(w, TAG - 2.0))
	Paint.paper(self, strip, Tokens.PAPER)
	var tip := strip.position + Vector2(9, strip.size.y / 2.0)
	var up := -1.0 if mine else 1.0
	draw_colored_polygon(PackedVector2Array([tip + Vector2(0, up * 5), tip + Vector2(5, -up * 4), tip + Vector2(-5, -up * 4)]), ink)
	Paint.text_centred(self, font, strip.get_center() + Vector2(7, 0), owner_tag, px, ink, strip.size.x - 22.0)
	if has_focus():
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.border_color = Tokens.PAPER
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))


func _notification(what: int) -> void:
	if what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
		queue_redraw()
