extends RefCounted
## Colour tokens for the two looks, and the copy that is data. See DESIGN.md › Visual system.
## Day and dusk change the whole page; the gold board, the river and both lacquers keep their
## identity in each look.

const DAY := {
	"ground": Color("#F1E9DA"), "panel": Color("#E3D6BF"), "ink": Color("#2A1B14"),
	"soft": Color("#5F4A3C"), "leaf": Color("#0E5558"), "on_leaf": Color("#F4FBF8"),
	"guide": Color("#B7A48A"), "field": Color("#E2BE7E"), "field_edge": Color("#6B3A1E"),
	"line": Color("#5A2F18"), "water": Color("#0F4A50"), "foam": Color("#BFE3DC"),
	"cinnabar": Color("#B3261E"), "cinnabar_ink": Color("#FFF0D2"),
	"black": Color("#1A1617"), "black_ink": Color("#D9F0EA"), "mark": Color("#0E4F54"),
	"shade": Color(0.0, 0.0, 0.0, 0.58),
}
const DUSK := {
	"ground": Color("#1B1614"), "panel": Color("#2B2320"), "ink": Color("#F5ECDD"),
	"soft": Color("#CDBCA8"), "leaf": Color("#7CC8C4"), "on_leaf": Color("#06201F"),
	"guide": Color("#57483F"), "field": Color("#C79F5E"), "field_edge": Color("#3A2114"),
	"line": Color("#3B1E0F"), "water": Color("#0C3A40"), "foam": Color("#A9D3CC"),
	"cinnabar": Color("#A3231A"), "cinnabar_ink": Color("#FFF0D2"),
	"black": Color("#131011"), "black_ink": Color("#D9F0EA"), "mark": Color("#0B4146"),
	"shade": Color(0.0, 0.0, 0.0, 0.70),
}
const LOOKS := ["auto", "day", "dusk"]
## Pictures (our own drawings), letters, or the Chinese character for each piece.
const FACES := ["pictures", "letters", "chinese"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/lacquer-river/"

## The four computer players. Names are not translated.
const NAMES := {"gentle": "Pearl", "fair": "Walter", "steady": "Nora", "sharp": "Viktor"}
const HEADS := [0, 1, 2, 3]
## First crossings are solved this many times before the game is offered.
const FIRST_STEPS_FOR_PLAY := 3


## Each look's tokens. "auto" follows the device's dark mode.
static func tokens(look: String) -> Dictionary:
	if look == "dusk" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return DUSK
	return DAY
