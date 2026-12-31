extends RefCounted
## Colour tokens for the two looks. See DESIGN.md › Visual system. A workshop painted in milk-paint
## green, walnut and birch; the paintings bring every other colour.

const DAY := {
	"ground": Color("#C6D6C4"), "panel": Color("#E6EDDF"), "ink": Color("#17251E"),
	"soft": Color("#3B4F44"), "leaf": Color("#8A2B1A"), "on_leaf": Color("#FFF6EA"),
	"guide": Color("#8BA192"), "tray": Color("#6A4429"), "tray_edge": Color("#3B2416"),
	"bed": Color("#DCC393"), "line": Color("#7A5A34"), "wood": Color("#B98750"), "kerf": Color("#2B1A0E"),
	"mark": Color("#8A2B1A"), "halo": Color("#FFE9A8"), "brass": Color("#D9A93A"),
	"shade": Color(0.05, 0.08, 0.06, 0.60),
}
const DUSK := {
	"ground": Color("#15201B"), "panel": Color("#24352D"), "ink": Color("#F3EEDF"),
	"soft": Color("#B7C8BC"), "leaf": Color("#F2A488"), "on_leaf": Color("#33100A"),
	"guide": Color("#4B6156"), "tray": Color("#8F6646"), "tray_edge": Color("#1C110A"),
	"bed": Color("#B59A6B"), "line": Color("#5C4224"), "wood": Color("#8F6A40"), "kerf": Color("#140B05"),
	"mark": Color("#6E1D0E"), "halo": Color("#FFE9A8"), "brass": Color("#E0B34A"),
	"shade": Color(0.0, 0.0, 0.0, 0.72),
}
const LOOKS := ["auto", "day", "dusk"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/whimwood/"


## Each look's tokens. "auto" follows the device's dark mode.
static func tokens(look: String) -> Dictionary:
	if look == "dusk" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return DUSK
	return DAY
