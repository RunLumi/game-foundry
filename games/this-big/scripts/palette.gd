extends RefCounted
## Colour tokens for the two looks. See DESIGN.md › Visual system. Three printing inks on oat paper by day; the
## same print on bottle green at night. The dice stay oat in both looks.

const DAY := {
	"ground": Color("#F3EBDA"), "panel": Color("#FCF7EC"), "ink": Color("#15302C"),
	"soft": Color("#43574F"), "main": Color("#1B4A42"), "on_main": Color("#FFFFFF"),
	"guide": Color("#9C9280"), "mark": Color("#A83218"), "sea": Color("#BCD6CB"), "table": Color("#EDE3CF"),
	"fish": Color("#D9573A"), "shade": Color(0.05, 0.12, 0.11, 0.55),
}
const DUSK := {
	"ground": Color("#14302B"), "panel": Color("#214640"), "ink": Color("#F6EEDD"),
	"soft": Color("#C5D5CB"), "main": Color("#F29A7C"), "on_main": Color("#14211E"),
	"guide": Color("#6F9187"), "mark": Color("#FFAE92"), "sea": Color("#33655B"), "table": Color("#193A34"),
	"fish": Color("#E8694B"), "shade": Color(0.0, 0.0, 0.0, 0.70),
}
## The dice and the mugs, the same in both looks.
const DIE := Color("#FFF9EC")
const PIP := Color("#15302C")
const DIE_EDGE := Color("#8A7F6B")
const ENAMEL := Color("#F7F3E8")
const RIM := Color("#1B4A42")
const LOOKS := ["auto", "day", "dusk"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/about/"  # has the address; the page of this game goes live only after its first release


## Each look's tokens. "auto" follows the device's dark mode.
static func tokens(look: String) -> Dictionary:
	if look == "dusk" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return DUSK
	return DAY
