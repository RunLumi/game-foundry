extends RefCounted
## The two games of Codeword Press. Both are the same kind of puzzle: every number stands for one
## letter. In Codewords the words cross in a grid, in Cryptograms they make a saying.
## Saves name a puzzle by its place in the list: add new ones at the end, never reorder.

const R = preload("res://scripts/rules.gd")
const Presses = preload("res://scripts/presses.gd")
const Sayings = preload("res://scripts/sayings.gd")

const CODEWORD := "codeword"
const CRYPTOGRAM := "cryptogram"
const IDS := [CODEWORD, CRYPTOGRAM]
## The step between two days' puzzles shares no factor with either count, so a daily puzzle comes
## back only after every other one.
const DAY_STEP := 7


static func count(id: String) -> int:
	return Sayings.LIST.size() if id == CRYPTOGRAM else R.LEVELS.size() + Presses.LIST.size()


static func puzzle(id: String, i: int) -> Dictionary:
	if id == CRYPTOGRAM:
		return Sayings.LIST[i]
	return R.LEVELS[i] if i < R.LEVELS.size() else Presses.LIST[i - R.LEVELS.size()]


static func daily(id: String, day: int) -> int:
	return posmod(day * DAY_STEP + 3, count(id))


static func title(id: String) -> String:
	return "Cryptograms" if id == CRYPTOGRAM else "Codewords"


## The solved saying, one line of text.
static func saying(p: Dictionary) -> String:
	return " ".join(R.slots(p).map(func(s: Array) -> String:
		return "".join(s.map(func(q: int) -> String: return p["answer"][p["codes"][q]]))))
