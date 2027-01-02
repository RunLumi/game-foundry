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
	"wall": Color("#463D6E"), "wall_line": Color("#332B55"), "roof": Color("#5B4F8A"), "far": Color("#12163A"),
	"frame": Color("#0E1028"), "lit": Color("#FFD76A"), "glow": Color("#FFE9A8"), "curtain": Color("#E2703A"),
	"dark": Color("#141938"), "slat": Color("#2A3060"), "sill": Color("#9C95C2"), "door": Color("#1F4B5A"),
	"pot": Color("#D9673A"), "bloom": Color("#FFFFFF"), "ring": Color("#FFFFFF"), "moon": Color("#FFF3C4"),
}
## What changes from street to street: walls, roofs, their lines, trim and doors. Every wall is dark enough for a
## lit window (3:1) and lets a closed one stand out (test_looks.gd). Harbour Road paints every house its own colour.
const DAY_STREETS := [
	[{"wall": Color("#81704E"), "wall_line": Color("#4D3A2A"), "roof": Color("#D2AC62"), "roof_line": Color("#A57F3C"), "band": Color("#F1E3C6"), "door": Color("#7A2F2A")}],
	[{"wall": Color("#B4624A"), "wall_line": Color("#8E4836"), "roof": Color("#4A2C3A"), "roof_line": Color("#9DB4CC"), "band": Color("#F1E3C6"), "door": Color("#2F5D50")}],
	[{"wall": Color("#70788A"), "wall_line": Color("#5A6173"), "roof": Color("#2F3E52"), "roof_line": Color("#223044"), "band": Color("#F1E3C6"), "door": Color("#6B3050")}],
	[{"wall": Color("#A86A34"), "wall_line": Color("#84501F"), "roof": Color("#5C2A33"), "roof_line": Color("#B5382F"), "band": Color("#FBEFD8"), "door": Color("#27505E")}],
	[
		{"wall": Color("#3E7F86"), "wall_line": Color("#2F666D"), "roof": Color("#2B3150"), "roof_line": Color("#1E2440"), "band": Color("#FFF6E4"), "door": Color("#A8402F")},
		{"wall": Color("#B2604F"), "wall_line": Color("#944B3D"), "roof": Color("#2B3150"), "roof_line": Color("#1E2440"), "band": Color("#FFF6E4"), "door": Color("#1F4B3F")},
		{"wall": Color("#4D72A3"), "wall_line": Color("#3C5C88"), "roof": Color("#2B3150"), "roof_line": Color("#1E2440"), "band": Color("#FFF6E4"), "door": Color("#8A2F3A")},
		{"wall": Color("#8D6A2C"), "wall_line": Color("#705320"), "roof": Color("#2B3150"), "roof_line": Color("#1E2440"), "band": Color("#FFF6E4"), "door": Color("#24507A")},
	],
	[{"wall": Color("#96443C"), "wall_line": Color("#74322D"), "roof": Color("#3B2831"), "roof_line": Color("#2A1B23"), "band": Color("#EBD9BC"), "door": Color("#1F4B3F")}],
]
const DUSK_STREETS := [
	[{"wall": Color("#494736"), "wall_line": Color("#2B2A22"), "roof": Color("#86734C"), "roof_line": Color("#5F5136"), "band": Color("#A79F8C"), "door": Color("#5A2A30")}],
	[{"wall": Color("#5E3A45"), "wall_line": Color("#472A34"), "roof": Color("#3A2A48"), "roof_line": Color("#5D6C92"), "band": Color("#A79F8C"), "door": Color("#1F4B5A")}],
	[{"wall": Color("#3F486B"), "wall_line": Color("#323A58"), "roof": Color("#596796"), "roof_line": Color("#46527C"), "band": Color("#AEB4CF"), "door": Color("#54294A")}],
	[{"wall": Color("#5B4530"), "wall_line": Color("#453322"), "roof": Color("#6E3A4A"), "roof_line": Color("#8C3A3C"), "band": Color("#B8AC98"), "door": Color("#1F4B5A")}],
	[
		{"wall": Color("#245059"), "wall_line": Color("#1A3E46"), "roof": Color("#4A4F82"), "roof_line": Color("#3A3F6C"), "band": Color("#B3B6CC"), "door": Color("#6E3030")},
		{"wall": Color("#623A42"), "wall_line": Color("#4B2A32"), "roof": Color("#4A4F82"), "roof_line": Color("#3A3F6C"), "band": Color("#B3B6CC"), "door": Color("#1F4B5A")},
		{"wall": Color("#31487A"), "wall_line": Color("#253860"), "roof": Color("#4A4F82"), "roof_line": Color("#3A3F6C"), "band": Color("#B3B6CC"), "door": Color("#5A2A3A")},
		{"wall": Color("#53461F"), "wall_line": Color("#3E3416"), "roof": Color("#4A4F82"), "roof_line": Color("#3A3F6C"), "band": Color("#B3B6CC"), "door": Color("#1F466C")},
	],
	[{"wall": Color("#532C3F"), "wall_line": Color("#3D1F2E"), "roof": Color("#5B4F8A"), "roof_line": Color("#463C70"), "band": Color("#9C95C2"), "door": Color("#1F4B5A")}],
]
const LOOKS := ["auto", "day", "dusk"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/about/"  # has the address; this game's own page goes live with its first release


## Each look's tokens. "auto" follows the device's dark mode.
static func tokens(look: String) -> Dictionary:
	if look == "dusk" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return DUSK
	return DAY


## The tokens of one look with the colours of one street, for the house with this number in it.
static func of_street(pal: Dictionary, street: int, i: int) -> Dictionary:
	var all: Array = DUSK_STREETS if pal == DUSK else DAY_STREETS
	var coats: Array = all[clampi(street, 0, all.size() - 1)]
	return pal.merged(coats[posmod(i, coats.size())], true)
