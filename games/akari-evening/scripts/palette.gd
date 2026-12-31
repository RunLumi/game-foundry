extends RefCounted
## The colours of the icon: indigo night, cobalt squares, amber light, a gold lamp. Every chapter
## of ten boards has its own hour of the night (page and dark squares); the light never changes.
## Contrast is checked in tests/test_colours.gd.

const PAGE := Color("#160C38")
const PAGE_ALT := Color("#2A1D5C")
const CREAM := Color("#FFF3D6")
const MUTED := Color("#C3BAE6")
const INK := Color("#1A1030")
const HOUSE := Color("#080516")
const EDGE := Color("#6F63B8")
const LINE := Color("#C3BAE666")
const LAMP := Color("#FFD24A")
const FLAME := Color("#FFF4C9")
const LIT_NEAR := Color("#E9A23B")
const LIT_FAR := Color("#A8702C")
const LAMP_SQUARE := Color("#4A2A14")
const WINDOW := Color("#FFE08A")
const WARN := Color("#FF9C8A")
const WARN_DEEP := Color("#7A1226")
const SHADE := Color("#05030FB3")
const CLEAR := Color(0, 0, 0, 0)

## page: behind everything; square: a dark open square.
const HOURS := [
	{"page": Color("#160C38"), "square": Color("#24379C")},
	{"page": Color("#2B0F3A"), "square": Color("#5A2E8C")},
	{"page": Color("#06203A"), "square": Color("#0F4E78")},
	{"page": Color("#0B2430"), "square": Color("#14504F")},
	{"page": Color("#1B1330"), "square": Color("#4A4684")},
]


static func hour_of(chapter: int) -> Dictionary:
	return HOURS[posmod(chapter, HOURS.size())]
