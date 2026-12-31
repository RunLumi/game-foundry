extends RefCounted
## Two typefaces (both SIL OFL): Comfortaa for titles, Manrope for the rest.

const DISPLAY := "res://fonts/Comfortaa-Variable.ttf"
const UI := "res://fonts/Manrope-Variable.ttf"


static func display() -> Font:
	var face := FontVariation.new()
	face.base_font = load(DISPLAY)
	face.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	face.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("lnum"): 1}
	return face


## Lining figures of one width, so that a running number does not shake.
static func ui(weight: int) -> Font:
	var face := FontVariation.new()
	face.base_font = load(UI)
	var server := TextServerManager.get_primary_interface()
	face.variation_opentype = {server.name_to_tag("wght"): weight}
	face.opentype_features = {server.name_to_tag("tnum"): 1, server.name_to_tag("lnum"): 1}
	return face
