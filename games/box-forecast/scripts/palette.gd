extends RefCounted
## Colour tokens for the two looks. See DESIGN.md › Look. A vermilion box, cream enamel and navy figures on a pale
## harbour morning; by night the same box under a lamp, on a navy quay.

const DAY := {
	"table": Color("#CDE5E0"), "on_table": Color("#12283F"), "soft_table": Color("#35535F"),
	"ground": Color("#FFF8E8"), "panel": Color("#FFFDF6"), "ink": Color("#12283F"), "soft": Color("#4A5A66"),
	"main": Color("#14466B"), "on_main": Color("#FFFFFF"), "guide": Color("#8FB3B1"),
	"shade": Color(0.04, 0.10, 0.15, 0.62), "glow": Color("#FFC21F"), "ring": Color("#C8321F"),
	"box": Color("#CF3A24"), "box_dark": Color("#8C1F13"), "well": Color("#4B1610"), "night": 0.0,
}
const NIGHT := {
	"table": Color("#0F1C2E"), "on_table": Color("#FFF1D6"), "soft_table": Color("#B4C6D6"),
	"ground": Color("#1B2D45"), "panel": Color("#243A56"), "ink": Color("#FFF3DC"), "soft": Color("#BCCBD9"),
	"main": Color("#FFC33D"), "on_main": Color("#23170A"), "guide": Color("#4D6A88"),
	"shade": Color(0.0, 0.0, 0.0, 0.70), "glow": Color("#FFC33D"), "ring": Color("#FFD978"),
	"box": Color("#B5352A"), "box_dark": Color("#64160E"), "well": Color("#260A08"), "night": 1.0,
}
const LOOKS := ["auto", "day", "night"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/about/"  # has the address


## Each look's tokens. "auto" follows the device's dark mode.
static func tokens(look: String) -> Dictionary:
	if look == "night" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return NIGHT
	return DAY
