extends RefCounted
## Colour tokens for the two looks. See DESIGN.md › Visual system. A cork board on a pale wall by day, the same
## board under a lamp in the evening. `papers` are the six papers; they are told apart by their edges as well.

const DAY := {
	"table": Color("#F1E9DA"), "ground": Color("#FBF6EC"), "panel": Color("#FFFFFF"), "ink": Color("#1F2A33"),
	"soft": Color("#4C5C68"), "main": Color("#0E6464"), "on_main": Color("#FFFFFF"), "guide": Color("#B5AB97"),
	"mark": Color("#A3271B"), "shade": Color(0.10, 0.13, 0.16, 0.58), "glow": Color("#FFC94D"),
	"cork": Color("#C9975E"), "grain": Color("#9C6E3C"), "frame": Color("#6E4A2B"), "pin": Color("#D8362A"),
	"papers": [Color("#FFF1A6"), Color("#FFC6BE"), Color("#BCE1F5"), Color("#CBEABD"), Color("#E2CFF5"), Color("#FFD7A3")],
}
const DUSK := {
	"table": Color("#1A2129"), "ground": Color("#242E38"), "panel": Color("#2F3E4B"), "ink": Color("#F7F0E3"),
	"soft": Color("#C2CBD3"), "main": Color("#F2B84B"), "on_main": Color("#1E1A10"), "guide": Color("#5E6F7F"),
	"mark": Color("#FF9D8A"), "shade": Color(0.0, 0.0, 0.0, 0.70), "glow": Color("#F2B84B"),
	"cork": Color("#7C5C3B"), "grain": Color("#5C4128"), "frame": Color("#3A2817"), "pin": Color("#D8362A"),
	"papers": [Color("#FFF1A6"), Color("#FFC6BE"), Color("#BCE1F5"), Color("#CBEABD"), Color("#E2CFF5"), Color("#FFD7A3")],  # paper stays paper under a lamp: the pin must show on it
}
const LOOKS := ["auto", "day", "dusk"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/about/"  # has the address; the page of this game goes live only after its first release


## Each look's tokens. "auto" follows the device's dark mode.
static func tokens(look: String) -> Dictionary:
	if look == "dusk" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return DUSK
	return DAY
