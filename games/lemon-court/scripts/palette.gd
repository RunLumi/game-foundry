extends RefCounted
## Colour tokens for the two looks. See DESIGN.md › Visual system. Limestone and cream glaze by day, slate by
## lantern light in the evening; four glaze colours and lemon yellow. The tiles stay cream in both looks.

const DAY := {
	"ground": Color("#F1E6CF"), "panel": Color("#FFFAEE"), "ink": Color("#1B2A45"),
	"soft": Color("#4A5570"), "main": Color("#1C4A8C"), "on_main": Color("#FFFFFF"),
	"guide": Color("#A89F8B"), "mark": Color("#9A3B00"), "lemon": Color("#F3C623"), "table": Color("#E9DDC5"),
	"shade": Color(0.06, 0.09, 0.18, 0.55),
}
const DUSK := {
	"ground": Color("#16243A"), "panel": Color("#26385A"), "ink": Color("#F7EFDC"),
	"soft": Color("#C3CADB"), "main": Color("#F3C623"), "on_main": Color("#1B2A45"),
	"guide": Color("#6A7A9C"), "mark": Color("#FFB454"), "lemon": Color("#F3C623"), "table": Color("#22344B"),
	"shade": Color(0.0, 0.0, 0.0, 0.70),
}
## The tiles: glaze, its lower edge, and the inks of fish, sun, leaf and star.
const GLAZE := Color("#FFF8E7")
const GLAZE_EDGE := Color("#C9B78F")
const GLAZE_HIGH := Color("#FFFFFF")
const INKS := [Color("#17519E"), Color("#B02A14"), Color("#2B6428"), Color("#5A1F63")]
const INKS_HIGH := [Color("#0B3A78"), Color("#7F1606"), Color("#17450F"), Color("#40104A")]
const LEMON_INK := Color("#1B2A45")
const LOOKS := ["auto", "day", "dusk"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/lemon-court/"


## Each look's tokens. "auto" follows the device's dark mode.
static func tokens(look: String) -> Dictionary:
	if look == "dusk" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return DUSK
	return DAY
