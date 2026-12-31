extends RefCounted
## Killer Sudoku Table palette: a table of inlaid wood on a dusty blue workshop bench, brass
## strips between the boxes, petrol ink for your numbers. See ../DESIGN.md.

const PAPER := Color("#D3E0E4")        # the bench: page and sheets
const PAPER_DEEP := Color("#BCCED5")   # tool keys, sheet wells
const CELL := Color("#FCF8EE")         # number keys, set chips, plain squares
const INK := Color("#17120E")          # sums, rules, text
const INK_SOFT := Color("#33444D")     # secondary text
const PEN := Color("#0F3D5C")          # your numbers, primary keys
const PEN_DEEP := Color("#082638")     # pressed keys, selected frame
const PEN_TINT := Color("#E9F1F3")     # row, column and box of the selected square, in the key
const HILITE := Color("#FFE57A")       # selected square
const HILITE_SOFT := Color("#FFF3C4")  # squares a hint is about
const RED := Color("#A01912")          # a number that does not fit, a number to cross out
const RED_TINT := Color("#FBE3DD")
const ON_PEN := Color("#FFFFFF")
const LINE := Color("#9FB6BF")         # sheet hairlines
const SHADOW := Color(0.05, 0.12, 0.16, 0.38)
const SEAM := Color("#2E1B10")         # the cut between two pieces of wood
const BRASS := Color("#D8AE4E")        # strips between the boxes, edge of a finished cage
const FRAME := Color("#4A2E1D")        # the table's edge
const WOODS := ["maple", "ash", "cherry", "pear", "walnut"]
