extends RefCounted
## Two typefaces (both SIL OFL): Piazzolla for the title and the numbers on the beads, Commissioner
## for everything else.

const DISPLAY := "res://fonts/Piazzolla-Variable.ttf"
const UI := "res://fonts/Commissioner-Variable.ttf"


static func display() -> Font:
	var face := _face(DISPLAY, 760, ["lnum"])
	face.spacing_space = 4  # the space of this face is narrow
	return face


## Lining figures of one width, so that a running number does not shake.
static func ui(weight: int) -> Font:
	return _face(UI, weight, ["tnum", "lnum"])


## For the beads.
static func figures() -> Font:
	return _face(DISPLAY, 800, ["lnum"])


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
