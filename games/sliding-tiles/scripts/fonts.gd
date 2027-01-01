extends RefCounted
## Two typefaces (both SIL OFL): Bitter, a slab that looks cut with a chisel, for the title and the
## numbers on the tiles; Fira Sans for everything else.

const DISPLAY := "res://fonts/Bitter-Variable.ttf"
const UI := "res://fonts/FiraSans-SemiBold.ttf"
const UI_BOLD := "res://fonts/FiraSans-ExtraBold.ttf"


static func display() -> Font:
	return _face(DISPLAY, 800)


## Figures of one width, so that a running number does not shake.
static func ui(bold: bool = false) -> Font:
	return _face(UI_BOLD if bold else UI, 0)


## For the tiles.
static func figures() -> Font:
	return _face(DISPLAY, 800)


static func _face(path: String, weight: int) -> FontVariation:
	var face := FontVariation.new()
	face.base_font = load(path)
	var server := TextServerManager.get_primary_interface()
	if weight > 0:
		face.variation_opentype = {server.name_to_tag("wght"): weight}
	face.opentype_features = {server.name_to_tag("lnum"): 1, server.name_to_tag("tnum"): 1}
	return face
