extends RefCounted
## Colour tokens for the two looks. See DESIGN.md › Visual system. By day a cafe with butter-yellow walls and oxblood
## wood; in the evening the same room with the lamps on. The board keeps its colours in both.

const DAY := {
	"ground": Color("#F7E7C1"), "panel": Color("#FFFAEC"), "ink": Color("#2B1512"), "soft": Color("#654A3E"),
	"main": Color("#8A1C2C"), "on_main": Color("#FFF8EA"), "guide": Color("#8F7460"), "mark": Color("#1F6B62"),
	"shade": Color(0.14, 0.05, 0.03, 0.60), "cafe": Color.WHITE,
}
const NIGHT := {
	"ground": Color("#1D1114"), "panel": Color("#35222A"), "ink": Color("#F9ECD8"), "soft": Color("#CDB6A6"),
	"main": Color("#8FD8C6"), "on_main": Color("#10231F"), "guide": Color("#85706A"), "mark": Color("#8FD8C6"),
	"shade": Color(0.02, 0.0, 0.01, 0.74), "cafe": Color(0.52, 0.47, 0.62),
}
## Board, pieces and powder, the same in both looks.
const CREAM := Color("#F6E7C6")
const CREAM_RING := Color("#A9793F")
const BLACK := Color("#2A2422")
const BLACK_RING := Color("#B7A89B")
const QUEEN := Color("#C3152B")
const QUEEN_RING := Color("#FFE3A8")
const STRIKER := Color("#FFFDF4")
const STRIKER_RING := Color("#1F6B62")
const POWDER := Color("#FFFFFF")
const LINE := Color("#0E4F48")  # the aiming line
const WOOD := Color("#E3BC7C")
const HOLE := Color("#1B0E0C")
const GOLD := Color("#E0A52B")
const LOOKS := ["auto", "day", "night"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/about/"  # has the address; the page of this game goes live only after its first release


## Each look's tokens. "auto" follows the device's dark mode.
static func tokens(look: String) -> Dictionary:
	if look == "night" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return NIGHT
	return DAY
