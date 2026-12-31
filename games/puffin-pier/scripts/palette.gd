extends RefCounted
## Colour tokens for the two looks. See DESIGN.md › Visual system. Day and dusk change the sky, the
## planks and the lamps; the birds keep their colours.

const DAY := {
	"ground": Color("#DCEBF2"), "panel": Color("#C3DBE7"), "ink": Color("#10293A"),
	"soft": Color("#36526A"), "leaf": Color("#B2380A"), "on_leaf": Color("#FFF8EE"),
	"guide": Color("#8FB2C4"), "table": Color("#FBF4E2"), "hole": Color("#E4D8BC"),
	"near": Color("#EAF1EC"), "line": Color("#D9541E"), "rail": Color("#17384E"),
	"rail_edge": Color("#2B587A"), "brass": Color("#F2C14E"), "mouth": Color("#08161F"),
	"plank": Color("#C29A6B"), "plank_line": Color("#A57C4F"), "sea": Color("#3C8CA8"),
	"sea_line": Color("#66ABC2"), "lamp_on": Color("#FFD24A"), "lamp_off": Color("#7C9AAA"),
	"ring": Color("#B2380A"), "chalk": Color("#1B6484"), "post": Color("#8A3B1B"), "bell": Color("#F2C14E"),
	"puck": Color("#33434E"), "puck_top": Color("#C7D3DA"), "shade": Color(0.0, 0.05, 0.08, 0.58),
}
const DUSK := {
	"ground": Color("#0D1D2A"), "panel": Color("#1B3143"), "ink": Color("#F4F0E3"),
	"soft": Color("#B4C7D3"), "leaf": Color("#FFA065"), "on_leaf": Color("#2A1003"),
	"guide": Color("#3D5A6D"), "table": Color("#E3D6B8"), "hole": Color("#C9BA97"),
	"near": Color("#D3D6C4"), "line": Color("#B8430F"), "rail": Color("#07121A"),
	"rail_edge": Color("#24435A"), "brass": Color("#F2C14E"), "mouth": Color("#020609"),
	"plank": Color("#5C452F"), "plank_line": Color("#45321F"), "sea": Color("#143A4C"),
	"sea_line": Color("#24586E"), "lamp_on": Color("#FFD86B"), "lamp_off": Color("#6D8A9B"),
	"ring": Color("#8A2C05"), "chalk": Color("#0F4C66"), "post": Color("#74300F"), "bell": Color("#F2C14E"),
	"puck": Color("#2A3842"), "puck_top": Color("#C7D3DA"), "shade": Color(0.0, 0.0, 0.0, 0.70),
}
const LOOKS := ["auto", "day", "dusk"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/puffin-pier/"


## Each look's tokens. "auto" follows the device's dark mode.
static func tokens(look: String) -> Dictionary:
	if look == "dusk" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return DUSK
	return DAY


## The table's colours with High contrast on.
static func strong(pal: Dictionary) -> Dictionary:
	var out := pal.duplicate()
	out.merge({"table": Color.WHITE, "near": Color.WHITE, "hole": Color.WHITE, "sea_line": Color.WHITE,
		"line": Color("#7A1E00"), "ring": Color("#7A1E00"), "chalk": Color("#00202E"), "puck": Color.BLACK,
		"puck_top": Color.WHITE, "post": Color("#4A1703"), "lamp_off": Color.WHITE, "rail": Color("#04121B")}, true)
	return out
