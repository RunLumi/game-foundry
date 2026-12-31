extends RefCounted
## Colour tokens for the two looks, and the copy that is data. See DESIGN.md › Visual system.
## Daylight is a sunlit plaster courtyard; Dusk is the same courtyard under lanterns. The four
## sides keep their hue and their mark in both.

const DAY := {
	"ground": Color("#F4ECD9"), "panel": Color("#E9DDC3"), "ink": Color("#2B2118"),
	"soft": Color("#5A4838"), "leaf": Color("#234B36"), "on_leaf": Color("#F6F1E3"),
	"guide": Color("#C4B38C"),
	"court": Color("#CDB98E"), "tile": Color("#F6EBD0"), "tile_edge": Color("#A8936A"),
	"lawn": Color("#A9C189"), "lawn_deep": Color("#7C9D62"), "star": Color("#7F6A42"),
	"rim": Color("#2B2118"),
	"side0": Color("#2A6F97"), "side1": Color("#B5462C"), "side2": Color("#D8A21F"), "side3": Color("#6C3A78"),
	"mark0": Color("#F7F1E1"), "mark1": Color("#F7F1E1"), "mark2": Color("#2B2118"), "mark3": Color("#F7F1E1"),
	"hint": Color("#0B6F6A"), "on_hint": Color("#F1FBF9"),
	"die": Color("#FBF6E8"), "pip": Color("#2B2118"),
	"shade": Color(0.17, 0.13, 0.09, 0.55),
	"cast": Color(0.20, 0.12, 0.05, 0.26), "shine": Color(1.0, 0.98, 0.90, 0.62), "glow": Color(0, 0, 0, 0),
	"leafage": Color("#4E7440"), "leaf_lit": Color("#A3BF6B"), "bloom": Color("#FBF6E8"),
}
const DUSK := {
	"ground": Color("#1F1A26"), "panel": Color("#2D2636"), "ink": Color("#F4ECDD"),
	"soft": Color("#CBBFB0"), "leaf": Color("#F0B95C"), "on_leaf": Color("#2A1B05"),
	"guide": Color("#5A5064"),
	"court": Color("#2A2431"), "tile": Color("#4A4254"), "tile_edge": Color("#17131C"),
	"lawn": Color("#3C5142"), "lawn_deep": Color("#2C3D31"), "star": Color("#C7BDD1"),
	"rim": Color("#0F0B14"),
	"side0": Color("#62AEDD"), "side1": Color("#E67A58"), "side2": Color("#F0C452"), "side3": Color("#C08FCD"),
	"mark0": Color("#16101C"), "mark1": Color("#16101C"), "mark2": Color("#16101C"), "mark3": Color("#16101C"),
	"hint": Color("#6FE3D6"), "on_hint": Color("#06201D"),
	"die": Color("#F4ECDD"), "pip": Color("#1F1A26"),
	"shade": Color(0.03, 0.02, 0.05, 0.7),
	"cast": Color(0.02, 0.01, 0.05, 0.42), "shine": Color(1.0, 0.86, 0.62, 0.20), "glow": Color(1.0, 0.74, 0.36, 0.014),
	"leafage": Color("#26382D"), "leaf_lit": Color("#5C7A55"), "bloom": Color("#E6DCEB"),
}
const LOOKS := ["auto", "day", "dusk"]
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const SUPPORT_URL := "https://runlumi.app/games/sixgate/"

## The four gardeners who play the computer's sides, by seat. Names are not translated.
const NAMES := ["Aloe", "Bay", "Cress", "Dill"]
## What marks each side's tokens, by seat. Shown as a drawn mark, spoken as a word.
const MARKS := ["ring", "bar", "dot", "diamond"]
const MARK_WORDS := ["Ring", "Bar", "Dot", "Diamond"]
const SEATS := ["off", "person", "easy", "steady", "sharp"]
const SPEEDS := ["calm", "brisk", "instant"]
## Seconds: the pause before a computer's roll and move, and one hop along the path.
const PACE := {"calm": {"beat": 0.75, "hop": 0.15}, "brisk": {"beat": 0.32, "hop": 0.075}, "instant": {"beat": 0.0, "hop": 0.0}}

## First-game lines. Each is shown only until the player has done what it teaches once.
const COACH := {
	"roll": "Tap the die to roll.",
	"move": "Tap a token with a halo. Its badge shows what happens.",
	"gate": "Only a six opens your gate.",
}
const COACH_BITS := {"roll": 1, "move": 2, "gate": 4}
const COACH_DONE := 7


static func tokens(look: String) -> Dictionary:
	if look == "dusk" or (look == "auto" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()):
		return DUSK
	return DAY
