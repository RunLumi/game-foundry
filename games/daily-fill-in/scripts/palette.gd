extends RefCounted
## Colour tokens for the two looks. See DESIGN.md › Look. Morning edition: newsprint, black ink, a yellow marker.
## Evening edition: the same page under a lamp.

const DAY := {
	"table": Color("#EDE6D6"), "on_table": Color("#1C2628"), "soft_table": Color("#4C5255"),
	"ground": Color("#FCFAF5"), "panel": Color("#FFFDF8"), "ink": Color("#1C2628"), "soft": Color("#4F5558"),
	"main": Color("#1C2628"), "on_main": Color("#FCFAF5"), "guide": Color("#BDB29C"),
	"shade": Color(0.11, 0.15, 0.16, 0.5), "glow": Color("#F7D774"), "ring": Color("#B23F2B"),
	"square": Color("#FFFEFA"), "black": Color("#1C2628"), "marker": Color("#F9DC7B"), "marker_edge": Color("#E3B93C"),
	"letter": Color("#1D3A6B"), "printed": Color("#1C2628"), "on_marker": Color("#1C2628"), "line": Color("#1C2628"), "night": 0.0,
}
const NIGHT := {
	"table": Color("#1B1A18"), "on_table": Color("#F3EAD8"), "soft_table": Color("#C3B9A5"),
	"ground": Color("#26241F"), "panel": Color("#322F29"), "ink": Color("#F6EEDD"), "soft": Color("#C9C0AE"),
	"main": Color("#F2CB5C"), "on_main": Color("#1E1A10"), "guide": Color("#5E584B"),
	"shade": Color(0.0, 0.0, 0.0, 0.66), "glow": Color("#F2CB5C"), "ring": Color("#FF9A7D"),
	"square": Color("#37332B"), "black": Color("#0C0B0A"), "marker": Color("#F2CB5C"), "marker_edge": Color("#C69A2A"),
	"letter": Color("#BFD6FF"), "printed": Color("#F6EEDD"), "on_marker": Color("#1E1A10"), "line": Color("#A79E8B"), "night": 1.0,
}
const LOOKS := ["auto", "day", "night"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/daily-fill-in/"


## Each look's tokens. "auto" follows the device's dark mode.
static func tokens(look: String) -> Dictionary:
	if look == "night" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return NIGHT
	return DAY
