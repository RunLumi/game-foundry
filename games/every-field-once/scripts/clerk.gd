extends RefCounted
## The parish clerk: every sentence the play screen says, as whole English sentences for I18n.t. Dry, exact,
## kind. A reason says what its rule in rules.gd concludes, and no more. Its premises are what the reasoning
## had worked out by then (a square that must be on the road, a way that is closed), which is not always
## something the player can see laid on the map; so a reason says "must be" and "are left", never "is" and
## "has". Host is main.gd.

const I18n = preload("res://scripts/i18n.gd")
const Rules = preload("res://scripts/rules.gd")
const Parish = preload("res://scripts/parish.gd")
const Save = preload("res://scripts/save.gd")

const COACH_DRAG := "Drag from one square to the next to lay the road."
const COACH_RING := "Carry on. The road calls at every field once and comes home."
const COACH_STONE := "A milestone counts the squares of its field that the road passes through."
const PROGRESS := "Fields called at: %d of %d."
const HOME := "Every field once. Home."
const HOME_HELPED := "Every field once. Home. The hint laid part of the road."
const FORK := "The road forks here."
const TWICE := "This field is called at more than once."
const OVER := "The road passes through more squares of this field than its milestone says."
const UNDER := "The road passes through fewer squares of this field than its milestone says."
const RING := "This ring is closed, but the road is not finished."
const FACING := "These two empty squares face each other across a hedge."
const MISSED := "The road does not call at this field."
const WRONG := "This stretch is not part of the road."
const RUNS := "The road runs here."
const CHOSEN := "Now choose a square beside this one."

## One sentence for each reason of rules.gd, by its number there. Only the reasons that lay a stretch (3, 6, 12
## and 14) can reach the status line; the others are here so that no reason is ever without true words.
const REASONS := {
	1: "This square already has its two stretches.",
	2: "Fewer than two ways are left here, so this square stays empty.",
	3: "This square must be on the road, and only two ways are left for it.",
	4: "This square stays empty, so no road runs into it.",
	5: "This field already has its way in and its way out.",
	6: "This field needs a way in and a way out, and only two gates are left.",
	7: "The number of this field is reached.",
	8: "This field needs every square still possible to reach its number.",
	9: "A field needs at least one square of road, and one is left.",
	10: "An empty square faces this one across a hedge.",
	11: "This stretch would close the road before it is finished.",
	12: "The squares of road in this field can only be joined by these stretches.",
	13: "This field has all the stretches its squares can hold.",
	14: "Without this stretch the road cannot be finished.",
	15: "With this stretch the road cannot be finished.",
}
## What a problem on the map is called in the status line, by its kind (rules.gd and main.gd).
const TROUBLE := {"fork": FORK, "gates": TWICE, "count": OVER, "ring": RING, "under": UNDER, "facing": FACING, "missed": MISSED}


## Why the hint names its stretch. Nothing is claimed where rules.gd gave no reason.
static func reason(h: Dictionary) -> String:
	if h.is_empty():
		return ""
	if h.get("wrong", false):
		return I18n.t(WRONG)
	var why := int(h.get("why", 0))
	return I18n.t(REASONS[why]) if REASONS.has(why) else I18n.t(RUNS)


## Where the reason looks: a square, a field or the stretch itself. "" when there is none.
static func subject_kind(h: Dictionary) -> String:
	if h.is_empty() or h.get("wrong", false):
		return ""
	var why := int(h.get("why", 0))
	if why in [Rules.R_FULL, Rules.R_DEAD, Rules.R_CELL, Rules.R_EMPTY, Rules.R_HEDGE]:
		return "square"
	if why in [Rules.R_GATES_DONE, Rules.R_GATES, Rules.R_COUNT_DONE, Rules.R_COUNT_ALL, Rules.R_LAST, Rules.R_INNER_ALL, Rules.R_INNER_DONE]:
		return "field"
	return ""


static func sentence(h) -> String:
	if h.done:
		return I18n.t(HOME_HELPED) if h.last_grade == Save.HELPED else I18n.t(HOME)
	if h.pointing >= 0:
		return reason(h.hint)
	if not h.trouble.is_empty():
		return I18n.t(TROUBLE[h.trouble[0]["kind"]])
	if h.selected >= 0:
		return I18n.t(CHOSEN)
	match h.coach_step():
		1:
			return I18n.t(COACH_DRAG)
		2:
			return I18n.t(COACH_RING)
		3:
			return I18n.t(COACH_STONE)
	return I18n.t(PROGRESS) % [h.called_at(), h.board.number.size()]


## "Long Furlong · 7"
static func place(i: int) -> String:
	return "%s · %d" % [I18n.t(Parish.PARISHES[Parish.parish_of(i)]), Parish.number(i)]


## A square in words, for screen readers: where it is, its milestone, and which ways the road leaves it.
static func square(h, c: int) -> String:
	var b = h.board
	var out: PackedStringArray = [I18n.t("Row %d, column %d") % [c / b.w + 1, c % b.w + 1]]
	var f: int = b.field[c]
	if b.number[f] >= 0 and Parish.stone_square(b, f) == c:
		out.append(I18n.t("milestone %d") % b.number[f])
	var ways: PackedStringArray = []
	for e in b.of[c]:
		if h.road[e]:
			var o: int = b.ends[e].y if b.ends[e].x == c else b.ends[e].x
			ways.append(I18n.t("up") if o == c - b.w else I18n.t("down") if o == c + b.w else I18n.t("left") if o == c - 1 else I18n.t("right"))
	if ways.is_empty():
		out.append(I18n.t("no road"))
	else:
		out.append(I18n.t("road") + " " + ", ".join(ways))
	if h.selected == c:
		out.append(I18n.t("chosen"))
	if h.pointing >= 0 and (b.ends[h.pointing].x == c or b.ends[h.pointing].y == c):
		out.append(I18n.t("the hint points here"))
	for t in h.trouble:
		if c in t["squares"]:
			out.append(I18n.t("marked"))
			break
	return ", ".join(out)


## How a map stands, for the parish map.
static func standing(is_done: bool, begun: bool) -> String:
	if is_done:
		return I18n.t("road finished")
	return I18n.t("road begun") if begun else I18n.t("no road yet")
