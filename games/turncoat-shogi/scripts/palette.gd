extends RefCounted
## Colour tokens for the two looks, and the copy that is data. See DESIGN.md › Visual system.
## Day and dusk change the whole page; the blue-grey flannel board and both coats keep their
## identity in each look.

const DAY := {
	"ground": Color("#E4E9EC"), "panel": Color("#D3DBE1"), "ink": Color("#1C2430"),
	"soft": Color("#46525F"), "leaf": Color("#A3203A"), "on_leaf": Color("#FFF6F2"),
	"guide": Color("#9AA7B3"), "cloth": Color("#567796"), "cloth_edge": Color("#2C4159"),
	"chalk": Color("#F4F9FC"), "camel": Color("#F0D3A0"), "camel_ink": Color("#2E1D0C"),
	"charcoal": Color("#1B1F26"), "charcoal_ink": Color("#F2EBDD"), "lining": Color("#9E1B34"),
	"lining_ink": Color("#FFF1E4"), "shade": Color(0.0, 0.0, 0.0, 0.58),
}
const DUSK := {
	"ground": Color("#1B2230"), "panel": Color("#273142"), "ink": Color("#EEF2F5"),
	"soft": Color("#B9C4CF"), "leaf": Color("#F29AA6"), "on_leaf": Color("#2A0A12"),
	"guide": Color("#4A586B"), "cloth": Color("#4C6C8B"), "cloth_edge": Color("#1E2E42"),
	"chalk": Color("#EAF2F8"), "camel": Color("#E8C78B"), "camel_ink": Color("#2A1A0A"),
	"charcoal": Color("#10131A"), "charcoal_ink": Color("#F2EBDD"), "lining": Color("#96192F"),
	"lining_ink": Color("#FFF1E4"), "shade": Color(0.0, 0.0, 0.0, 0.70),
}
const LOOKS := ["auto", "day", "dusk"]
## Pictures (our own drawings), letters, or the Japanese character for each piece.
const FACES := ["pictures", "letters", "japanese"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/turncoat-shogi/"

## The three computer players. Names are not translated.
const NAMES := {"gentle": "Mabel", "fair": "Hugo", "steady": "Arlo", "sharp": "Freya"}
const HEADS := [0, 1, 2, 3]
## First fittings are solved this many times before the game is offered.
const FIRST_STEPS_FOR_PLAY := 3

## Each look's tokens. "auto" follows the device's dark mode.
static func tokens(look: String) -> Dictionary:
	if look == "dusk" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return DUSK
	return DAY
