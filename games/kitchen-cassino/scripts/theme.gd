extends RefCounted
## Kitchen Table Cassino tokens: palette, type and the few surfaces the screens are made of
## (DESIGN.md "Palette" and "Type"). tests/test_contrast.gd checks PAIRS.

const Look = preload("res://scripts/kit/skin.gd")

const OILCLOTH := Color("#2F524B")
const OILCLOTH_CHECK := Color("#37605A")
const PAPER := Color("#FAF4E6")
const INK := Color("#1F2A2B")
const ON_CLOTH := Color("#FAF4E6")
const BEECH := Color("#D9A968")
const ENAMEL_RED := Color("#A8332A")
const ENAMEL_BLUE := Color("#24527F")
const SPRING := Color("#8A9096")
const BUTTER := Color("#F2D16B")
## Numbers burnt into the peg.
const BURNT := Color("#3F220B")
const SOFT_INK := Color("#4E5B58")
const PAPER_SHADE := Color("#ECE1C8")
const CARD_WHITE := Color("#FFFDF7")
const SUIT_GREEN := Color("#1B6636")
const SUIT_BLUE := Color("#1F5AA6")

## Text pairs [ink, ground, least ratio].
const PAIRS := [
	[INK, PAPER, 4.5], [ON_CLOTH, OILCLOTH, 4.5], [ON_CLOTH, OILCLOTH_CHECK, 4.5],
	[ENAMEL_RED, PAPER, 4.5], [ENAMEL_BLUE, PAPER, 4.5], [PAPER, ENAMEL_RED, 4.5],
	[PAPER, ENAMEL_BLUE, 4.5], [BURNT, BEECH, 4.5], [INK, BEECH, 4.5], [INK, BUTTER, 4.5],
	[SOFT_INK, PAPER, 4.5], [INK, PAPER_SHADE, 4.5], [INK, CARD_WHITE, 4.5],
	[ENAMEL_RED, CARD_WHITE, 4.5], [SUIT_GREEN, CARD_WHITE, 4.5], [SUIT_BLUE, CARD_WHITE, 4.5],
]

const FLOOR := 16
const BODY := 18
const LARGE_SCALE := 1.2

## "Larger text", set by the app before a screen is built.
static var large := false
static var _title: Font
static var _ui: Font
static var _bold: Font


static func px(base: int) -> int:
	return maxi(FLOOR, int(round(base * (LARGE_SCALE if large else 1.0))))


static func title_font() -> Font:
	if _title == null:
		_title = Look.font("res://fonts/Bitter-Variable.ttf", 700, {}, {"lnum": 1, "tnum": 1})
	return _title


static func ui_font() -> Font:
	if _ui == null:
		_ui = Look.font("res://fonts/Commissioner-Variable.ttf", 500)
	return _ui


static func bold_font() -> Font:
	if _bold == null:
		_bold = Look.font("res://fonts/Commissioner-Variable.ttf", 700)
	return _bold


static func fonts() -> Array:
	return [title_font(), ui_font(), bold_font()]


static func flat(fill: Color, radius: int = 8, edge: Color = Color(0, 0, 0, 0), edge_w: int = 0,
		shadow: int = 0, pad: int = 8) -> StyleBoxFlat:
	return Look.box(fill, radius, edge, edge_w, Color(0, 0, 0, 0.28) if shadow > 0 else Color(0, 0, 0, 0),
		shadow, Vector2(0, shadow * 0.6), Vector4(pad, pad * 0.6, pad, pad * 0.6))


static func label(text: String, size: int = BODY, color: Color = INK, font: Font = null,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", font if font != null else ui_font())
	l.add_theme_font_size_override("font_size", px(size))
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", -2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A paper button: ink on a paper strip with a thicker lower edge, like a folded tag.
static func paper_button(text: String, size: int = BODY, fill: Color = PAPER, ink: Color = INK) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = text
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(52, 52)
	var normal := flat(fill, 8, fill.darkened(0.28), 1, 3, 10)
	normal.border_width_bottom = 4
	var down := flat(fill.darkened(0.08), 8, fill.darkened(0.35), 1, 1, 10)
	down.border_width_top = 3
	var focus := Look.focus_ring(BUTTER, 8)
	Look.dress(b, {"normal": normal, "hover": normal, "pressed": down, "disabled": normal,
		"focus": focus, "ink": ink, "ink_disabled": ink}, bold_font(), px(size))
	return b


## An invisible button laid over something drawn by hand. It keeps its accessibility name.
static func bare(b: Button, name: String) -> void:
	var none := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(k, none)
	b.accessibility_name = name
	b.focus_mode = Control.FOCUS_ALL
