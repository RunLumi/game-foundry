extends RefCounted
## Colour tokens for the two looks. See DESIGN.md › Visual system. Cut paper: peach and aubergine by day, plum and
## moonlight at night. The rooms are dim in both looks, so that the light is what one sees.

const DAY := {
	"table": Color("#F7DCC4"), "ground": Color("#FFF1E2"), "panel": Color("#FFFAF3"), "ink": Color("#3A2236"),
	"soft": Color("#6A4A5C"), "main": Color("#A93A22"), "on_main": Color("#FFFFFF"), "guide": Color("#C9A48C"),
	"mark": Color("#A3271B"), "wall": Color("#E9B592"), "shade": Color(0.17, 0.08, 0.16, 0.58),
	"beam": Color("#FFD866"), "glow": Color("#FFB648"), "sky": Color("#FFF0B8"), "dawn": Color("#FFC98A"),
}
const DUSK := {
	"table": Color("#1F1830"), "ground": Color("#2B2242"), "panel": Color("#3A2F57"), "ink": Color("#FCEFE0"),
	"soft": Color("#CDBEDC"), "main": Color("#F6BC5A"), "on_main": Color("#2A1A2C"), "guide": Color("#7C6C9C"),
	"mark": Color("#FF9D8A"), "wall": Color("#574880"), "shade": Color(0.0, 0.0, 0.0, 0.70),
	"beam": Color("#E3EEFF"), "glow": Color("#9DBBFF"), "sky": Color("#F2F6FF"), "dawn": Color("#8FA6E8"),
}
## The floors of the six rooms of the house, before the light comes: [one square, the next].
const FLOORS := [
	[Color("#4B5A80"), Color("#425073")], [Color("#6A4657"), Color("#5F3E4E")], [Color("#5C4636"), Color("#523E30")],
	[Color("#514A80"), Color("#484272")], [Color("#34606A"), Color("#2E555F")], [Color("#5A4A62"), Color("#504158")],
]
const NIGHT := Color("#141030")  # laid over the floors in the dusk look
const LOOKS := ["auto", "day", "dusk"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/about/"  # has the address; the page of this game goes live only after its first release


## Each look's tokens. "auto" follows the device's dark mode.
static func tokens(look: String) -> Dictionary:
	if look == "dusk" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return DUSK
	return DAY


static func floor_of(part: int, odd: bool, night: bool) -> Color:
	var c: Color = FLOORS[part][1 if odd else 0]
	return c.lerp(NIGHT, 0.38) if night else c
