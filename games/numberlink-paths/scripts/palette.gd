extends RefCounted
## A small town seen from above on a bright morning: pale stone streets, red and slate roofs, trees,
## and one strong color for each tram line. Contrast is checked in tests/test_colors.gd.

const PAGE := Color("#F5EEDF")
const CARD := Color("#FFFCF5")
const STREET := Color("#E3D9C3")
const SEAM := Color("#CFC3A8")
const TEXT := Color("#1D2F38")
const MUTED := Color("#4C5B63")
const EDGE := Color("#857C66")
const FAINT := Color("#857C6666")
const LEAD := Color("#1E5F68")  # the one filled key, and what is chosen
const ON_LEAD := Color("#FFFFFF")
const RAIL := Color("#FFF8E8")
const WARN := Color("#A32A1C")
const SHADE := Color("#1D2F3899")
const CLEAR := Color(0, 0, 0, 0)
const ROOFS := [Color("#B9654A"), Color("#8C97A0"), Color("#C98B5A"), Color("#A3584A")]
const TREE := Color("#7E9A62")
const TREE_LIGHT := Color("#98B27A")

## One color for each line, all dark enough for a white number. The first two are the icon's.
const LINES := [Color("#1E5F68"), Color("#AD480C"), Color("#5B3F9E"), Color("#4C6B12"), Color("#B0285A"),
	Color("#1F5FBF"), Color("#6B4423"), Color("#3C4650"), Color("#8A2F9A"), Color("#B3261E")]


static func line(index: int) -> Color:
	return LINES[posmod(index, LINES.size())]
