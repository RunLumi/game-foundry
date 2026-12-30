extends RefCounted
## One plain sentence saying why a hinted move is good (DESIGN §Core loop). Pure and static:
## reads the board and the move, never mutates either. Branches are checked in priority order.

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")


## Returns exactly one short sentence. Never empty. `searcher` names whoever chose the move
## in the last branch ("Rosa" for the neighbour hint, "the search" in two-player mode).
static func reason(board: Array, move: Dictionary, side: int, _jumps_required: bool, searcher: String = "Rosa") -> String:
	var caps: Array = move["captures"]
	if caps.size() >= 2:
		return I18n.t("It takes %s.") % P.count(caps.size())
	if caps.size() == 1:
		return I18n.t("It takes one.")
	if move["crowns"]:
		return I18n.t("It crowns a king.")
	var path: Array = move["path"]
	var from: int = path[0]
	var end: int = path[path.size() - 1]
	var after: Array = R.apply(board, move)
	var threatened: Array = _victims(board, -side)
	if threatened.has(from) and not _victims(after, -side).has(end):
		return I18n.t("It moves out of danger.")
	var after_victims: Array = _victims(after, -side)
	if after_victims.is_empty():
		return I18n.t("Nothing can jump it there.")
	if not after_victims.has(end):
		return I18n.t("It lands where it cannot be jumped.")
	if searcher == "the search":
		return I18n.t("It is the strongest move the search sees.")
	return I18n.t("It is the strongest move %s sees.") % searcher


## Indices of `by`'s opponent pieces that some capture by `by` could jump, on `board`.
static func _victims(board: Array, by: int) -> Array:
	var out: Array = []
	for m in R.captures(board, by):
		for j in m["captures"]:
			if not out.has(j):
				out.append(j)
	return out

