extends RefCounted
## The sheets of plates and dice made by dev/render_art.gd.

const PLATE := Vector2(200, 270)
const DIE := 220.0
const STANDING := 0
const CHOSEN := 1
const DOWN := 4
## A plate on its way down, by how far it has fallen (0..1).
const FALL := [[0.10, 0], [0.45, 2], [0.85, 3], [2.0, 4]]

static var _sheets := {}


static func sheet(name: String) -> Texture2D:
	if not _sheets.has(name):
		_sheets[name] = load("res://assets/art/%s.webp" % name)
	return _sheets[name]


static func plate(ci: CanvasItem, n: int, row: int, at: Rect2, tint: Color = Color.WHITE) -> void:
	ci.draw_texture_rect_region(sheet("plates"), at, Rect2(Vector2((n - 1) * PLATE.x, row * PLATE.y), PLATE), tint)


static func falling(how_far: float) -> int:
	for f in FALL:
		if how_far <= f[0]:
			return f[1]
	return DOWN


## `turn` is 0 or 1 for the two ways a resting die lies, 2 for one that tumbles (`value` is then any picture).
static func die(ci: CanvasItem, value: int, turn: int, at: Rect2, tint: Color = Color.WHITE) -> void:
	ci.draw_texture_rect_region(sheet("dice"), at, Rect2(Vector2((value - 1) * DIE, turn * DIE), Vector2(DIE, DIE)), tint)
