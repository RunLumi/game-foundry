## Shared tokens and copy for Farkle Table (DESIGN.md §Visual system). Data only, plus one formatter.
extends RefCounted

const FELT := Color("#1F4A3A")
const FELT_DEEP := Color("#163829")
const WALNUT := Color("#5B3B26")
const WALNUT_DARK := Color("#3A2416")
const IVORY := Color("#FFF8EA")
const PIP := Color("#1E2B26")
const BRASS := Color("#D8B26A")
const BRASS_EDGE := Color("#8F6E2E")
const CHALK := Color("#E9DFC8")
const EMBER := Color("#E0866A")
const EMBER_PLATE := Color("#0F2019")
const SHADOW := Color(0, 0, 0, 0.35)

const FONT_DISPLAY := "res://fonts/Alegreya-Variable.ttf"
const FONT_UI := "res://fonts/Figtree-Variable.ttf"
const PAPER := Color("#FBF3DC")
const PAPER_LINE := Color("#C9D3C4")
const PAPER_INK := Color("#22302A")
const PENCIL := Color("#59615A")
const RED := Color("#A3261A")
const HINT := Color("#F2C14E")
const NAMES := ["Cora", "Sam", "Ben", "Vera"]
const REST_FACES := [5, 2, 6, 3, 1, 4]
const JITTER := [Vector2(-5, 3), Vector2(4, -4), Vector2(-2, -5), Vector2(6, 5), Vector2(-6, -2), Vector2(3, 3)]
const TILT := [-0.10, 0.07, -0.04, 0.09, -0.06, 0.05]


## 12450 as this language writes it; the separator comes from the string table.
static func fmt(n: int) -> String:
	var mark := TranslationServer.translate("sep|1,000").trim_prefix("sep|").trim_prefix("1").trim_suffix("000")
	var digits := str(absi(n))
	var out := ""
	var count := 0
	for i in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = mark + out
	return (mark_ltr() + "\u2212" if n < 0 else "") + out


## Keeps a sign in front of its number in Arabic, Hebrew, Persian and Urdu. Empty elsewhere.
static func mark_ltr() -> String:
	return "\u200e" if TranslationServer.get_locale().get_slice("_", 0) in ["ar", "he", "fa", "ur"] else ""
