extends RefCounted
## Colour tokens for the two looks. See DESIGN.md › Visual system. By day a tenement in pastel mosaic tiles against a
## morning sky; by night the same house with its lamps on. Cards stay cream in both looks.

const DAY := {
	"ground": Color("#EAF3EC"), "panel": Color("#FFFDF6"), "ink": Color("#0F2A2E"), "soft": Color("#3E5558"),
	"main": Color("#B23F14"), "on_main": Color("#FFFFFF"), "guide": Color("#6F8583"), "mark": Color("#A8321A"),
	"shade": Color(0.03, 0.10, 0.11, 0.58), "sky": Color("#9FD3DC"), "sky_low": Color("#FBE3C6"), "sun": Color("#FFF3CF"),
	"far": Color("#86B3B8"), "near": Color("#5C8E95"), "concrete": Color("#C9C2B2"), "street": Color("#3E5558"),
	"rail": Color("#12505A"), "walls": [Color("#F0B9A8"), Color("#BFE0CF"), Color("#F6DF9B"), Color("#B9D6E8")],
}
const NIGHT := {
	"ground": Color("#0C1B22"), "panel": Color("#1A3039"), "ink": Color("#F4EFE0"), "soft": Color("#B9CACB"),
	"main": Color("#FFB35C"), "on_main": Color("#1C1206"), "guide": Color("#64808A"), "mark": Color("#FFA08A"),
	"shade": Color(0.0, 0.0, 0.02, 0.72), "sky": Color("#14264A"), "sky_low": Color("#6B3F5E"), "sun": Color("#F4EAC8"),
	"far": Color("#1E3557"), "near": Color("#12233D"), "concrete": Color("#4A5058"), "street": Color("#0A1218"),
	"rail": Color("#08191E"), "walls": [Color("#7A4338"), Color("#2F6354"), Color("#77602A"), Color("#35597A")],
}
## The cards, the same in both looks.
const CARD := Color("#FFF9EC")
const CARD_EDGE := Color("#7F8A80")
const GOLD := Color("#E9A21B")
const NAVY := Color("#0F2A2E")
const TEAL := Color("#12505A")
## Clubs, diamonds, hearts, spades: two colours as printed, or four.
const TWO := [Color("#0F2A2E"), Color("#B3261E"), Color("#B3261E"), Color("#0F2A2E")]
const FOUR := [Color("#1B6440"), Color("#1B559E"), Color("#B3261E"), Color("#0F2A2E")]
## The same with High contrast on.
const TWO_STRONG := [Color("#061518"), Color("#8C0E18"), Color("#8C0E18"), Color("#061518")]
const FOUR_STRONG := [Color("#0C4A2B"), Color("#0E3F7E"), Color("#8C0E18"), Color("#061518")]
const LOOKS := ["auto", "day", "night"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/about/"  # has the address; the page of this game goes live only after its first release


## Each look's tokens. "auto" follows the device's dark mode.
static func tokens(look: String) -> Dictionary:
	if look == "night" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return NIGHT
	return DAY
