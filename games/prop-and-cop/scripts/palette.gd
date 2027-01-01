extends RefCounted
## Colour tokens for the two looks. See DESIGN.md › Visual system. By day a cream and crimson railway carriage with
## a green travelling rug; by night the same compartment with the lamp on. Cards stay cream in both looks.

const DAY := {
	"ground": Color("#F3E8CF"), "panel": Color("#FFF9EA"), "ink": Color("#16203C"), "soft": Color("#454C64"),
	"main": Color("#8A1C2D"), "on_main": Color("#FFFFFF"), "guide": Color("#86795F"), "mark": Color("#A3201F"),
	"rug": Color("#2C5646"), "rug_a": Color("#1D3F35"), "rug_b": Color("#B9923A"), "shade": Color(0.05, 0.07, 0.14, 0.58),
	"sky": Color("#F2C98A"), "sky_low": Color("#FBE9C4"), "sun": Color("#FFF6DC"), "far": Color("#8FA79A"),
	"mid": Color("#4F7F62"), "near": Color("#244B3B"), "house": Color("#8A1C2D"), "glow": Color("#FBE9C4"),
}
const NIGHT := {
	"ground": Color("#131A2E"), "panel": Color("#232D4A"), "ink": Color("#F6ECD6"), "soft": Color("#C2C8DA"),
	"main": Color("#EDBE55"), "on_main": Color("#17150E"), "guide": Color("#6B7597"), "mark": Color("#FF9C88"),
	"rug": Color("#1C3A32"), "rug_a": Color("#122A24"), "rug_b": Color("#7E672F"), "shade": Color(0.0, 0.0, 0.02, 0.72),
	"sky": Color("#1E2C55"), "sky_low": Color("#3A4A7C"), "sun": Color("#F5EBCB"), "far": Color("#2B3A66"),
	"mid": Color("#1C2A4C"), "near": Color("#0E1730"), "house": Color("#0E1730"), "glow": Color("#F4C55C"),
}
## The cards, the same in both looks.
const CARD := Color("#FCF6E9")
const CARD_EDGE := Color("#8C8168")
const GOLD := Color("#E0A526")
const NAVY := Color("#16203C")
## Clubs, diamonds, hearts, spades: two colours as printed, or four.
const TWO := [Color("#16203C"), Color("#B01F2B"), Color("#B01F2B"), Color("#16203C")]
const FOUR := [Color("#1B6440"), Color("#1B559E"), Color("#B01F2B"), Color("#16203C")]
## The same with High contrast on.
const TWO_STRONG := [Color("#0A0F20"), Color("#8C0E18"), Color("#8C0E18"), Color("#0A0F20")]
const FOUR_STRONG := [Color("#0C4A2B"), Color("#0E3F7E"), Color("#8C0E18"), Color("#0A0F20")]
const LOOKS := ["auto", "day", "night"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/about/"  # has the address; the page of this game goes live only after its first release


## Each look's tokens. "auto" follows the device's dark mode.
static func tokens(look: String) -> Dictionary:
	if look == "night" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return NIGHT
	return DAY
