extends RefCounted
## Colour tokens for the two looks. See DESIGN.md › Visual system. Autumn: hedge green around the garden, cream paper
## for words, pumpkin for the one button that goes on; by night plum and lantern light.

const DAY := {
	"table": Color("#20392B"), "on_table": Color("#FFF1D6"), "soft_table": Color("#D5DDB8"),
	"ground": Color("#FFF3DC"), "panel": Color("#FFFAEF"), "ink": Color("#2C2018"), "soft": Color("#66503C"),
	"main": Color("#B23F08"), "on_main": Color("#FFFFFF"), "guide": Color("#C6A982"), "mark": Color("#A3271B"),
	"shade": Color(0.07, 0.10, 0.06, 0.62), "glow": Color("#FFB545"), "air": Color("#FFFFFF"),
}
const DUSK := {
	"table": Color("#1B1526"), "on_table": Color("#FFEBCB"), "soft_table": Color("#CDBBD6"),
	"ground": Color("#2A2138"), "panel": Color("#382C4A"), "ink": Color("#FFEFD8"), "soft": Color("#D2BFD8"),
	"main": Color("#F7A83E"), "on_main": Color("#2A1606"), "guide": Color("#7E6A96"), "mark": Color("#FF9D8A"),
	"shade": Color(0.0, 0.0, 0.0, 0.70), "glow": Color("#FFC05A"), "air": Color("#8F8CC4"),
}
## What the light becomes when the last pumpkin is in and only the cellar shines.
const EVENING := Color("#8C86C6")
const LOOKS := ["auto", "day", "dusk"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/about/"  # has the address; the page of this game goes live only after its first release


## Each look's tokens. "auto" follows the device's dark mode.
static func tokens(look: String) -> Dictionary:
	if look == "dusk" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return DUSK
	return DAY
