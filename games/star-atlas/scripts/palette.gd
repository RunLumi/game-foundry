extends RefCounted
## A hand-colored star chart by day, the night of the icon once it is solved. Nine washes for the
## regions, one ink for everything drawn on them. Contrast is checked in tests/test_colors.gd.

const PAGE := Color("#141C46")
const PAGE_ALT := Color("#26336E")
const CREAM := Color("#FFF6E0")
const MUTED := Color("#BFC8EA")
const INK := Color("#10163A")
const EDGE := Color("#6D7CC4")
const LINE := Color("#BFC8EA66")
const GOLD := Color("#F5D27A")
const CROWN := Color("#FFC93F")
const NIGHT := Color("#1C2A5C")
const WARN := Color("#FF9C8A")
const WARN_DEEP := Color("#B3122F")
const SHADE := Color("#060A1FB3")
const CLEAR := Color(0, 0, 0, 0)

const WASHES := [
	Color("#F39A86"), Color("#F6D365"), Color("#8FD3A0"), Color("#86BDF0"), Color("#C2A4EE"),
	Color("#F7C3DA"), Color("#D3B48C"), Color("#7FD6D6"), Color("#F4F4F0"),
]
