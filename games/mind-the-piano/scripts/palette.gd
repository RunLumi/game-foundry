extends RefCounted
## Colour tokens for the two looks, and the copy that is data. See DESIGN.md › Visual system.
## Day and dusk change the page and the light on the floor; the furniture keeps its colours.

const DAY := {
	"ground": Color("#DDE7E3"), "panel": Color("#C8D8D2"), "ink": Color("#16262B"),
	"soft": Color("#3F565C"), "leaf": Color("#8E2F23"), "on_leaf": Color("#FFF6EE"),
	"guide": Color("#9DB3AD"), "wall": Color("#22383E"), "wall_edge": Color("#3A555C"),
	"floor": Color("#E3C79A"), "floor_dark": Color("#D9BA89"), "floor_line": Color("#C6A673"),
	"mark": Color("#0B4F6C"), "paper": Color("#FBF8F0"), "note": Color("#1B1B1F"), "stave": Color("#8B8578"),
	"shade": Color(0.0, 0.0, 0.0, 0.58),
}
const DUSK := {
	"ground": Color("#10191C"), "panel": Color("#1C2A2E"), "ink": Color("#EEF4F0"),
	"soft": Color("#B4C6C4"), "leaf": Color("#F0A58F"), "on_leaf": Color("#2A0E08"),
	"guide": Color("#3B5055"), "wall": Color("#060B0D"), "wall_edge": Color("#33474D"),
	"floor": Color("#B89768"), "floor_dark": Color("#AC8B5D"), "floor_line": Color("#957548"),
	"mark": Color("#06283A"), "paper": Color("#E9E2D2"), "note": Color("#1B1B1F"), "stave": Color("#857E6E"),
	"shade": Color(0.0, 0.0, 0.0, 0.70),
}
const LOOKS := ["auto", "day", "dusk"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/mind-the-piano/"


## Each look's tokens. "auto" follows the device's dark mode.
static func tokens(look: String) -> Dictionary:
	if look == "dusk" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return DUSK
	return DAY
