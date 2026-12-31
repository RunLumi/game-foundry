extends RefCounted
## A brick wall at night in the teal of the icon, dark glass tubes, and six colors of light.
## Contrast is checked in tests/test_colors.gd.

const PAGE := Color("#0C2226")
const PAGE_ALT := Color("#1A3D44")
const WALL := Color("#0F282D")
const JOINT := Color("#1B3A41")
const CREAM := Color("#FFF6E3")
const MUTED := Color("#B9D2D3")
const INK := Color("#08191C")
const EDGE := Color("#5E9097")
const LINE := Color("#B9D2D366")
const GOLD := Color("#FFC45E")
const GLASS := Color("#527078")
const SHINE := Color("#8CAAB0")
const WARN := Color("#FFB09E")
const SHADE := Color("#040D0FB8")
const CLEAR := Color(0, 0, 0, 0)

## The light of a sign: gold like the icon first, then one color per board in turn.
const LIGHTS := [Color("#FFC45E"), Color("#FFA08A"), Color("#7CF0C2"), Color("#FF9CC4"), Color("#86CDFF"), Color("#CDB0FF")]


static func light(index: int) -> Color:
	return LIGHTS[posmod(index, LIGHTS.size())]
