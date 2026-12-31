extends RefCounted
## Two typefaces (both SIL OFL): Bricolage Grotesque for titles, Commissioner for the rest.

const DISPLAY := "res://fonts/BricolageGrotesque-Variable.ttf"
const UI := "res://fonts/Commissioner-Variable.ttf"


static func display() -> Font:
	return _cut(DISPLAY, {"wght": 800, "opsz": 40, "wdth": 92})


## Lining figures of one width, so that a running number does not shake.
static func ui(weight: int) -> Font:
	return _cut(UI, {"wght": weight})


static func _cut(path: String, axes: Dictionary) -> Font:
	var variation := FontVariation.new()
	variation.base_font = load(path)
	var server := TextServerManager.get_primary_interface()
	var tags := {}
	for axis in axes:
		tags[server.name_to_tag(axis)] = axes[axis]
	variation.variation_opentype = tags
	variation.opentype_features = {server.name_to_tag("tnum"): 1, server.name_to_tag("lnum"): 1}
	return variation
