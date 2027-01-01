extends RefCounted
## Colour tokens for the two looks. See DESIGN.md › Visual system. A street after dark: brick and a peach horizon
## early in the evening, slate and indigo at midnight. Text stands only on the pavement, the sign and the pages.

const DAY := {
	"sky_top": Color("#5C7DB8"), "sky_low": Color("#F6C9A0"), "star": Color("#FFF6DD"),
	"ground": Color("#F4E8D6"), "kerb": Color("#8A7A6A"), "panel": Color("#FFFAF0"), "ink": Color("#1D2140"),
	"soft": Color("#4B5070"), "main": Color("#1E2C66"), "on_main": Color("#FFFFFF"), "guide": Color("#B9AC9A"),
	"sign": Color("#1F4B3F"), "on_sign": Color("#FFFFFF"), "shade": Color(0.06, 0.07, 0.16, 0.6),
	"wall": Color("#B4624A"), "wall_line": Color("#8E4836"), "roof": Color("#4A2C3A"), "far": Color("#6B7FA8"),
	"frame": Color("#3A2230"), "lit": Color("#FFD76A"), "glow": Color("#FFE9A8"), "curtain": Color("#E2703A"),
	"dark": Color("#27325A"), "slat": Color("#3F4C7C"), "sill": Color("#E9D9C2"), "door": Color("#2F5D50"),
	"pot": Color("#C9552B"), "bloom": Color("#FFFFFF"), "ring": Color("#FFFFFF"), "moon": Color("#FFF3C4"),
}
const DUSK := {
	"sky_top": Color("#090D28"), "sky_low": Color("#232A5C"), "star": Color("#E9EDFF"),
	"ground": Color("#161A35"), "kerb": Color("#3B4170"), "panel": Color("#262C54"), "ink": Color("#F6EEDC"),
	"soft": Color("#BEC3DE"), "main": Color("#F2C24F"), "on_main": Color("#1A1630"), "guide": Color("#5A6090"),
	"sign": Color("#F6EEDC"), "on_sign": Color("#161A35"), "shade": Color(0.0, 0.0, 0.0, 0.7),
	"wall": Color("#463D6E"), "wall_line": Color("#332B55"), "roof": Color("#1B1736"), "far": Color("#12163A"),
	"frame": Color("#0E1028"), "lit": Color("#FFD76A"), "glow": Color("#FFE9A8"), "curtain": Color("#E2703A"),
	"dark": Color("#141938"), "slat": Color("#2A3060"), "sill": Color("#6A6390"), "door": Color("#1F4B5A"),
	"pot": Color("#D9673A"), "bloom": Color("#FFFFFF"), "ring": Color("#FFFFFF"), "moon": Color("#FFF3C4"),
}
const LOOKS := ["auto", "day", "dusk"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/about/"  # has the address; this game's own page goes live with its first release


## Each look's tokens. "auto" follows the device's dark mode.
static func tokens(look: String) -> Dictionary:
	if look == "dusk" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return DUSK
	return DAY
