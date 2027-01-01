extends RefCounted
## Colour tokens for the two looks. See DESIGN.md › Visual system. The plan of an old house in winter light by
## day, the same house by lamplight in the evening. Rooms are told apart by their walls, not by their floors.

const DAY := {
	"table": Color("#E4ECEE"), "ground": Color("#F6FAFA"), "panel": Color("#FFFFFF"), "ink": Color("#1C2B33"),
	"soft": Color("#47606B"), "main": Color("#8A3B12"), "on_main": Color("#FFFFFF"), "guide": Color("#A9B8BE"),
	"mark": Color("#8F200F"), "shade": Color(0.09, 0.14, 0.17, 0.58), "glow": Color("#FFC94D"),
	"floor": Color("#EAD6B4"), "floor2": Color("#DFC79E"), "wall": Color("#1C2B33"), "frame": Color("#5B4632"),
	"screen": Color("#274A3D"), "lattice": Color("#E9CC7E"), "wind": Color("#FFFFFF"), "wind_edge": Color("#20608F"),
}
const DUSK := {
	"table": Color("#141C22"), "ground": Color("#1E2A33"), "panel": Color("#2A3A46"), "ink": Color("#F3EEE4"),
	"soft": Color("#BFCAD1"), "main": Color("#F2B84B"), "on_main": Color("#1E1A10"), "guide": Color("#587080"),
	"mark": Color("#FFB9AB"), "shade": Color(0.0, 0.0, 0.0, 0.70), "glow": Color("#F2B84B"),
	"floor": Color("#5E4E38"), "floor2": Color("#54452F"), "wall": Color("#F1E8D6"), "frame": Color("#2B2118"),
	"screen": Color("#12261E"), "lattice": Color("#E9CC7E"), "wind": Color("#FFFFFF"), "wind_edge": Color("#8FC7EE"),
}
const LOOKS := ["auto", "day", "dusk"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/about/"  # has the address; the page of this game goes live only after its first release


## Each look's tokens. "auto" follows the device's dark mode.
static func tokens(look: String) -> Dictionary:
	if look == "dusk" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return DUSK
	return DAY
