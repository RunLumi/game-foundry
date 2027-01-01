extends RefCounted
## Colour tokens (DESIGN.md › Look). By day: pasture, barley, plough, orchard, stubble and meadow between dark
## hedges, a chalk lane with a dark edge. By night the same land under a moon; the lane is still the lightest
## thing. With High contrast the fields are plain and only their patterns differ (field_map.gd uses "plain").
## Six crops: crop0..crop5 and the colour of each one's pattern, mark0..mark5.

const DAY := {
	"ground": Color("#EFE6CE"), "panel": Color("#FBF6E4"), "ink": Color("#1C2618"), "soft": Color("#46523F"),
	"main": Color("#24502C"), "on_main": Color("#FFFFFF"), "guide": Color("#B8AE90"), "strip": Color("#E2D7B4"),
	"crop0": Color("#A5CB74"), "mark0": Color("#5C8A38"),
	"crop1": Color("#E8C95E"), "mark1": Color("#A07A1C"),
	"crop2": Color("#B9835A"), "mark2": Color("#6E4324"),
	"crop3": Color("#79B070"), "mark3": Color("#24592C"),
	"crop4": Color("#F0E2A6"), "mark4": Color("#A88C3C"),
	"crop5": Color("#C9DB90"), "mark5": Color("#6F8C3A"),
	"plain": Color("#FFFFFF"), "sun": Color("#FFFBE0"),
	"hedge": Color("#1E4226"), "hedge_hi": Color("#3E7A45"),
	"lane": Color("#FFFDF2"), "lane_edge": Color("#2E241A"), "post": Color("#1C2618"),
	"stone": Color("#FFFDF2"), "stone_ink": Color("#1C2618"), "alarm": Color("#A3160F"), "alarm_back": Color("#FFFDF2"), "hint": Color("#123E9C"), "hint_back": Color("#FFFDF2"), "cart": Color("#8A2F1A"),
}
const NIGHT := {
	"ground": Color("#0F1719"), "panel": Color("#1B2629"), "ink": Color("#F4EDD6"), "soft": Color("#BAC4B2"),
	"main": Color("#EBCB5E"), "on_main": Color("#18180E"), "guide": Color("#52625C"), "strip": Color("#162124"),
	"crop0": Color("#35593F"), "mark0": Color("#78AC88"),
	"crop1": Color("#5E5830"), "mark1": Color("#B8AC62"),
	"crop2": Color("#4A342C"), "mark2": Color("#A47E66"),
	"crop3": Color("#24493E"), "mark3": Color("#6EB092"),
	"crop4": Color("#5A573E"), "mark4": Color("#B4AE7E"),
	"crop5": Color("#3F6048"), "mark5": Color("#8EB888"),
	"plain": Color("#000000"), "sun": Color("#C9D6C0"),
	"hedge": Color("#040908"), "hedge_hi": Color("#1E3A2E"),
	"lane": Color("#F8F3DE"), "lane_edge": Color("#020405"), "post": Color("#F4EDD6"),
	"stone": Color("#F8F3DE"), "stone_ink": Color("#0C1214"), "alarm": Color("#FF9A86"), "alarm_back": Color("#020405"), "hint": Color("#9CCBFF"), "hint_back": Color("#020405"), "cart": Color("#EBCB5E"),
}
const LOOKS := ["auto", "day", "night"]
const CROPS := 6
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/about/"  # has the address; this game's own page goes live with its first release


## Each look's tokens. "auto" follows the device's dark mode.
static func tokens(look: String) -> Dictionary:
	if look == "night" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return NIGHT
	return DAY
