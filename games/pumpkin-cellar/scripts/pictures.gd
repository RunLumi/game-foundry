extends RefCounted
## The painted things (assets/art, made by art/paint.sh). Each picture shows 1.5 x 1.5 squares; the square it stands
## on is a little below the middle, because everything is seen slightly from the front.

const WIDE := 1.5
const SINK := 0.13
const ROLL := 12
const PACES := 4
const THINGS := 3

static var _kept := {}


static func get_one(what: String) -> Texture2D:
	if not _kept.has(what):
		_kept[what] = load("res://assets/art/%s.png" % what)
	return _kept[what]


static func draw(ci: CanvasItem, what: String, middle: Vector2, side: float, tint := Color.WHITE, big := 1.0) -> void:
	var s := side * WIDE * big
	ci.draw_texture_rect(get_one(what), Rect2(middle - Vector2(s, s) * 0.5 - Vector2(0, SINK * side * big), Vector2(s, s)), false, tint)


## `way`: 0 right, 1 down, 2 left, 3 up.
static func badger(way: int, pace: int) -> String:
	return "badger_%d" % ([0, 3, 2, 1][way] * PACES + posmod(pace, PACES))


## `turn`: 0 to 1 through one square.
static func rolling(way: int, turn: float) -> String:
	var k := int(turn * ROLL) % ROLL
	match way:
		0: return "rollx_%d" % k
		2: return "rollx_%d" % ((ROLL - k) % ROLL)
		3: return "rollz_%d" % k
	return "rollz_%d" % ((ROLL - k) % ROLL)
