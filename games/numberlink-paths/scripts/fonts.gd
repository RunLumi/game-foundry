extends RefCounted
## Two typefaces (both SIL OFL): Jost for titles and line numbers, plain as the plates on a tram;
## Commissioner for the rest.

const DISPLAY := "res://fonts/Jost-Variable.ttf"
const UI := "res://fonts/Commissioner-Variable.ttf"


static func display() -> Font:
	return _face(DISPLAY, 600)


## Figures of one width, so that a running number does not shake.
static func ui(weight: int) -> Font:
	return _face(UI, weight)


static func _face(path: String, weight: int) -> Font:
	var face := FontVariation.new()
	face.base_font = load(path)
	var server := TextServerManager.get_primary_interface()
	face.variation_opentype = {server.name_to_tag("wght"): weight}
	face.opentype_features = {server.name_to_tag("tnum"): 1, server.name_to_tag("lnum"): 1}
	return face
