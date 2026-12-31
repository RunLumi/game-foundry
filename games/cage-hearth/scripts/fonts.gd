extends RefCounted
## Two typefaces (both SIL OFL): Vollkorn for the title, Sofia Sans for everything else.

const DISPLAY := "res://fonts/Vollkorn-Variable.ttf"
const UI := "res://fonts/SofiaSans-Variable.ttf"


static func display() -> Font:
	return _face(DISPLAY, 700, ["lnum"])


## Lining figures of one width, so that a running number does not shake.
static func ui(weight: int) -> Font:
	return _face(UI, weight, ["tnum", "lnum"])


## For the board: figures with their natural width, so that a clue like 294× stays in its square.
static func figures() -> Font:
	return _face(UI, 700, ["pnum", "lnum"])


static func _face(path: String, weight: int, features: Array) -> FontVariation:
	var face := FontVariation.new()
	face.base_font = load(path)
	var server := TextServerManager.get_primary_interface()
	face.variation_opentype = {server.name_to_tag("wght"): weight}
	var on := {}
	for name in features:
		on[server.name_to_tag(name)] = 1
	face.opentype_features = on
	return face
