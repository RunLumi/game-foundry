extends RefCounted
## Colours for Slowstep. Every text colour is listed in TEXT_PAIRS with the ground it stands on;
## test_contrast.gd checks 4.5:1, and 7:1 for High contrast.

const TABLE: Color = Color("dfe3c8")      # the lichen-green page
const SHEET: Color = Color("f1ecdb")      # handmade paper; the paintings are toned to it
const INK: Color = Color("22262a")
const INK_SOFT: Color = Color("4a5147")   # second lines on the page
const MOSS: Color = Color("3d5232")       # the Step button
const MOSS_PRESSED: Color = Color("2e3f25")
const CREAM: Color = Color("f6f3e4")
const VERMILION: Color = Color("a8321f")  # the seal, and nothing else
const CHIP: Color = Color("edf0da")
const CHIP_EDGE: Color = Color("6f7d61")
const TRACK: Color = Color("b9c1a0")
const BLOT: Color = Color("1f2328")
const SHADOW: Color = Color(0.16, 0.2, 0.1, 0.28)

const HC_TABLE: Color = Color("ffffff")
const HC_SHEET: Color = Color("fbf9f0")
const HC_INK: Color = Color("0d0f10")
const HC_MOSS: Color = Color("1c2a15")
const HC_EDGE: Color = Color("0d0f10")

const TEXT_PAIRS: Array = [
    [INK, TABLE, "text on the page"],
    [INK_SOFT, TABLE, "second lines on the page"],
    [INK, CHIP, "text on a chip"],
    [CREAM, MOSS, "text on the Step button"],
    [CREAM, MOSS_PRESSED, "text on the pressed Step button"],
    [SHEET, VERMILION, "number in the seal"],
]
const HC_TEXT_PAIRS: Array = [
    [HC_INK, HC_TABLE, "High contrast: text on the page"],
    [HC_INK, CREAM, "High contrast: text on a chip"],
    [CREAM, HC_MOSS, "High contrast: text on the Step button"],
]
