extends RefCounted
## The sea cliff an erne watches from: fog and slate by day, deep water by night, beak yellow for
## the square in hand, lichen green for a word found. Contrast figures are in DESIGN.md.

const DAY := {
	"bg": Color("#e4ecee"), "panel": Color("#ffffff"), "ink": Color("#12242e"), "sub": Color("#36505d"),
	"cell": Color("#ffffff"), "edge": Color("#54707f"), "word": Color("#ffe7ad"), "cursor": Color("#f4b93a"),
	"found": Color("#cfe3d6"), "accent": Color("#1f5168"), "accent_ink": Color("#ffffff"),
	"key": Color("#ffffff"), "key_edge": Color("#8aa0ab"), "vowel": Color("#d5e7f0"),
}
const NIGHT := {
	"bg": Color("#0d1a21"), "panel": Color("#162b35"), "ink": Color("#eef4f5"), "sub": Color("#bfd2da"),
	"cell": Color("#1c3542"), "edge": Color("#7e9ba8"), "word": Color("#4f421c"), "cursor": Color("#f4b93a"),
	"found": Color("#1d4636"), "accent": Color("#9fd3ec"), "accent_ink": Color("#0d1a21"),
	"key": Color("#1c3542"), "key_edge": Color("#5f7c89"), "vowel": Color("#27516a"),
}
const DARK_ON_CURSOR := Color("#12242e")


static func tokens(look: String) -> Dictionary:
	return NIGHT if look == "night" else DAY
