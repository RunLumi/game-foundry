extends RefCounted
## The look of Chalk Sixty-Six in one place: slate, chalk, one red chalk, brass and beech wood
## (DESIGN.md, Palette), the two type families, and the few surface builders every screen uses.
## Nothing here knows about the game's rules.
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

# --- colours -------------------------------------------------------------------------------
const SLATE := Color("#24312D")        ## the writing surface
const SLATE_DEEP := Color("#18211E")   ## shadows, the frame's inside edge
const SLATE_RAISED := Color("#31413C") ## a wiped patch: buttons and rows on the slate
const CHALK := Color("#F5F2E9")        ## white chalk: all writing on slate
const CHALK_SOFT := Color("#CDD4CA")   ## chalk half wiped: secondary writing
const RED_CHALK := Color("#F4A396")    ## the one coloured chalk: the closer's line, warnings
const BRASS := Color("#E0BC68")        ## the slate's corner fittings: the main action
const BRASS_INK := Color("#241A05")    ## writing on brass
const BEECH := Color("#DDBE90")        ## the table top
const BEECH_SHADE := Color("#C4A06C")  ## plank joints, grain
const WOOD_INK := Color("#2A1C0E")     ## writing on the table
const FRAME := Color("#8A5A33")        ## the slate's wooden frame
const PAPER := Color("#FBF7EC")        ## card stock and the rule card
const PAPER_INK := Color("#1C1B1F")
const PAPER_SOFT := Color("#4A4640")   ## secondary writing on paper
const CARD_RED := Color("#B3261E")
const CARD_BLUE := Color("#1B4FA3")    ## diamonds in the four-colour deck
const CARD_GREEN := Color("#1C6B3C")   ## clubs in the four-colour deck
const CARD_BACK := Color("#2F5E55")
const CARD_BACK_LINE := Color("#DCE9E2")
const SHADOW := Color(0, 0, 0, 0.28)

const HAND_FONT := "res://fonts/Caveat-Variable.ttf"
const SANS_FONT := "res://fonts/SourceSans3-Variable.ttf"
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const TERMS_URL := "https://runlumi.app/games/terms/"

## Sizes in canvas units (the canvas is 375 wide on a phone).
const TOUCH := 48.0
const TEXT := 18
const TEXT_SMALL := 16
const TITLE := 34
const NUMBER := 44

static var _faces := {}


## The chalk hand: numbers, names and titles.
static func hand(weight: int = 700) -> Font:
	return _face(HAND_FONT, weight)


## The plain sans: everything that is read rather than glanced at.
static func sans(weight: int = 450) -> Font:
	return _face(SANS_FONT, weight)


static func _face(path: String, weight: int) -> Font:
	var key := "%s@%d" % [path, weight]
	if not _faces.has(key):
		_faces[key] = Look.font(path, weight, {}, {"lnum": 1})
		_link([_faces[key]])
	return _faces[key]


## After the language changes every face needs that language's fallbacks. False when the
## language cannot be drawn on this device (the caller then stays in English).
static func relink() -> bool:
	return _link(_faces.values())


static func _link(faces: Array) -> bool:
	var ok := true
	for f: Font in faces:
		var is_hand := f is FontVariation and (f as FontVariation).base_font != null \
			and (f as FontVariation).base_font.resource_path == HAND_FONT
		# Letters the chalk hand lacks (Greek, for one) come from the sans before any device font.
		var lead: Array = [sans(450)] if is_hand else []
		ok = I18n.attach_fallbacks([f], true, lead) and ok
	return ok


## Gives `c` the keyboard focus at the end of the frame, if it is still on the screen by then.
## The callback keeps the node's id, not the node: a slate that is wiped before the frame ends
## frees its buttons, and a callback holding a freed node makes the engine report an error.
static func focus_later(c: Control) -> void:
	if not is_instance_valid(c):
		return
	var id := c.get_instance_id()
	(func() -> void:
		var node := instance_from_id(id) as Control
		if node != null and not node.is_queued_for_deletion() and node.is_inside_tree() and node.is_visible_in_tree():
			node.grab_focus()).call_deferred()


# --- writing -------------------------------------------------------------------------------

static func write(parent: Node, text: String, size: int = TEXT, ink: Color = CHALK, chalk_hand: bool = false,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Look.label(parent, text, hand(700) if chalk_hand else sans(450), size, ink, align, true)
	return l


## One line that never wraps (numbers, names in a row).
static func mark(parent: Node, text: String, size: int, ink: Color = CHALK, chalk_hand: bool = true) -> Label:
	var l := Look.label(parent, text, hand(700) if chalk_hand else sans(600), size, ink, HORIZONTAL_ALIGNMENT_CENTER, false)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l


# --- surfaces ------------------------------------------------------------------------------

static func slate_box(radius: int = 10, raised: bool = false) -> StyleBoxFlat:
	return Look.box(SLATE_RAISED if raised else SLATE, radius, Color(CHALK, 0.0), 0)


## A button chalked on the slate: an outlined, wiped patch.
static func chalk_button(text: String, size: int = TEXT) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(TOUCH, TOUCH)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.focus_mode = Control.FOCUS_ALL
	var normal := Look.box(SLATE_RAISED, 10, Color(CHALK, 0.55), 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(14, 8, 14, 8))
	var down := Look.box(SLATE_DEEP, 10, CHALK, 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(14, 8, 14, 8))
	var off := Look.box(SLATE, 10, Color(CHALK, 0.2), 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(14, 8, 14, 8))
	Look.dress(b, {"normal": normal, "hover": normal, "pressed": down, "disabled": off,
		"focus": Look.focus_ring(BRASS, 10), "ink": CHALK, "ink_disabled": Color(CHALK, 0.45)}, sans(600), size)
	return b


## The main action of a screen: a brass plate.
static func brass_button(text: String, size: int = 20) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(TOUCH, 52)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.focus_mode = Control.FOCUS_ALL
	var pad := Vector4(18, 8, 18, 10)
	var normal := Look.box(BRASS, 12, Color("#8C6A1E"), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad)
	normal.border_width_bottom = 4
	var down := Look.box(BRASS.darkened(0.12), 12, Color("#8C6A1E"), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad)
	down.border_width_top = 3
	var off := Look.box(Color("#7C7358"), 12, Color("#5A5340"), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad)
	Look.dress(b, {"normal": normal, "hover": normal, "pressed": down, "disabled": off,
		"focus": Look.focus_ring(CHALK, 12), "ink": BRASS_INK, "ink_disabled": Color("#2B2718")}, sans(700), size)
	return b


## A button on the wooden table: dark wood with light writing.
static func wood_button(text: String, size: int = TEXT) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(TOUCH, TOUCH)
	b.focus_mode = Control.FOCUS_ALL
	var pad := Vector4(12, 6, 12, 8)
	var normal := Look.box(Color("#4A2F18"), 12, Color("#2A1A0C"), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad)
	normal.border_width_bottom = 4
	var down := Look.box(Color("#3A2411"), 12, Color("#2A1A0C"), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad)
	down.border_width_top = 3
	var off := Look.box(Color("#6E5A48"), 12, Color("#4E3F31"), 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad)
	Look.dress(b, {"normal": normal, "hover": normal, "pressed": down, "disabled": off,
		"focus": Look.focus_ring(SLATE_DEEP, 12), "ink": CHALK, "ink_disabled": Color("#1D140B")}, sans(700), size)
	return b


## A switch row on the slate: the label left, a drawn tick box right (see tick.gd for the drawing).
static func dress_switch(b: BaseButton, size: int = TEXT) -> void:
	b.custom_minimum_size = Vector2(TOUCH, 52)
	b.focus_mode = Control.FOCUS_ALL
	var pad := Vector4(12, 8, 56, 8)
	var normal := Look.box(SLATE_RAISED, 10, Color(CHALK, 0.0), 0, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad)
	Look.dress(b, {"normal": normal, "hover": normal, "pressed": normal, "disabled": normal,
		"focus": Look.focus_ring(BRASS, 10), "ink": CHALK, "ink_disabled": Color(CHALK, 0.5)}, sans(500), size)


## Beech planks seen from above, built once: plank joints and a quiet grain.
static func wood_texture(width: int = 256, height: int = 256) -> ImageTexture:
	var img := Image.create(width, height, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 66
	var plank := 64
	for y in height:
		var streak := rng.randf_range(-0.018, 0.018)
		for x in width:
			var p := x / plank
			var tone := 0.025 * sin(p * 2.3 + 0.7) + streak * (1.0 + 0.5 * sin(x * 0.11 + p))
			var c := BEECH.lightened(maxf(tone, 0.0)).darkened(maxf(-tone, 0.0))
			if x % plank == 0:
				c = BEECH_SHADE.darkened(0.12)
			elif x % plank == 1:
				c = BEECH.lightened(0.06)
			img.set_pixel(x, y, c)
	# A few knots and long grain lines.
	for i in 40:
		var gx := rng.randi_range(2, width - 3)
		var gy := rng.randi_range(0, height - 1)
		var run := rng.randi_range(18, 70)
		for k in run:
			var yy := (gy + k) % height
			if gx % plank > 1:
				img.set_pixel(gx, yy, img.get_pixel(gx, yy).darkened(0.07))
	return ImageTexture.create_from_image(img)


## Slate with faint wiped-chalk clouds.
static func slate_texture(size: int = 128) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for y in size:
		for x in size:
			var cloud := 0.5 + 0.25 * sin(x * TAU / size) * cos(y * TAU / size * 2.0) + 0.25 * sin((x + y) * TAU / size)
			var v := 0.012 * cloud + rng.randf() * 0.012
			img.set_pixel(x, y, SLATE.lightened(v))
	return ImageTexture.create_from_image(img)
