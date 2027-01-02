extends RefCounted
## Colour tokens and type of Cluster Clear (DESIGN.md, Palette and Type): sea glass on a
## pale beach, in a tray of dark wet slate. tests/test_contrast.gd measures the pairs.

const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")

const SAND := Color("#F1ECE0")        # the beach behind everything
const SHEET := Color("#FBF8F1")       # a card laid on the beach
const DRIFT := Color("#DDD0B4")       # driftwood: the tray's frame, quiet buttons
const DRIFT_EDGE := Color("#8A7653")
const BED := Color("#1F3A43")         # wet slate inside the tray
const BED_MARK := Color("#36555F")    # the empty places, barely there
const INK := Color("#17313A")         # writing on sand
const INK_SOFT := Color("#46606A")    # second-rank writing on sand
const SEA := Color("#17606A")         # the main button and chosen switches
const FOAM := Color("#FFFFFF")        # writing on SEA, and rings on the slate
const SUN := Color("#FFD25E")         # the chosen group and the shown way
const WARN := Color("#8F3B1E")        # a warning written on sand
const PIECE_INK := Color("#10262D")   # the mark pressed into each piece

## Aqua, amber, green, blue, rose. Each also has its own mark, so colour is never alone.
const GLASS: Array[Color] = [
	Color("#7DD6CA"), Color("#F0B04C"), Color("#8CC46F"), Color("#93B4F0"), Color("#EC9AB8"),
]

const DISPLAY_PATH := "res://fonts/Literata-Variable.ttf"
const TEXT_PATH := "res://fonts/SofiaSans-Variable.ttf"

static var _fonts := {}


static func _font(key: String, path: String, weight: int, axes: Dictionary, features: Dictionary) -> Font:
	if not _fonts.has(key):
		_fonts[key] = Look.font(path, weight, axes, features)
	return _fonts[key]


## Literata, for titles.
static func title_font() -> Font:
	return _font("title", DISPLAY_PATH, 650, {"opsz": 30}, {})


## Sofia Sans, for everything read.
static func text_font() -> Font:
	return _font("text", TEXT_PATH, 480, {}, {"lnum": 1})


static func bold_font() -> Font:
	return _font("bold", TEXT_PATH, 750, {}, {"lnum": 1, "tnum": 1})


## Gives every font fallbacks for the current language, and with `with_names` for the names of
## all languages too (the language list; it costs time, so the start does without). False when
## a letter of the language cannot be drawn on this device: the caller then shows English.
static func relink_fonts(with_names: bool = false) -> bool:
	var read := I18n.attach_fallbacks([text_font(), bold_font()], with_names)
	var titles := I18n.attach_fallbacks([title_font()], with_names, [text_font()])
	return read and titles


## Drops the cached fonts (tests that change language use a fresh chain).
static func forget_fonts() -> void:
	_fonts.clear()
