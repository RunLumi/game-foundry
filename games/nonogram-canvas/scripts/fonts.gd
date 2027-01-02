extends RefCounted
## Bricolage Grotesque for titles and for the numbers around the canvas, where its narrow cut keeps long
## rows of numbers readable; Commissioner for the rest. Both SIL OFL.

const DISPLAY := "res://fonts/BricolageGrotesque-Variable.ttf"
const UI := "res://fonts/Commissioner-Variable.ttf"


static func display() -> Font:
	return _face(DISPLAY, {"wght": 700, "wdth": 92, "opsz": 24})


static func numbers() -> Font:
	return _face(DISPLAY, {"wght": 650, "wdth": 75, "opsz": 14})


static func ui(weight: int) -> Font:
	return _face(UI, {"wght": weight})


static func _face(path: String, axes: Dictionary) -> Font:
	var face := FontVariation.new()
	face.base_font = load(path)
	var server := TextServerManager.get_primary_interface()
	var cut := {}
	for axis in axes:
		cut[server.name_to_tag(axis)] = axes[axis]
	face.variation_opentype = cut
	face.opentype_features = {server.name_to_tag("lnum"): 1}
	return face
