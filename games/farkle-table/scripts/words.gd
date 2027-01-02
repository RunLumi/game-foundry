extends RefCounted
## Sentences about dice, choices and rules, in the player's language. Static only.

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")

const SPECIALS := {"straight": "Straight", "pairs": "Three pairs", "triplets": "Two triplets", "fourtwo": "Four alike and a pair"}
const RULES := {
	"open": "To get on the board", "last": "A last turn for the others", "ones": "Three ones", "more": "Four, five, six alike",
	"straight": "Straight, 1 to 6", "pairs": "Three pairs", "triplets": "Two triplets", "fourtwo": "Four alike and a pair", "strikes": "Three farkles in a row",
}
const ABOUT := ["stops early", "takes some risk", "rolls on", "plays the exact odds"]


## "4 4 4 = 400 + 5 = 50". Digits and signs only, except the combinations of all six dice.
static func sum(dice: Array, house: Dictionary) -> String:
	var out := PackedStringArray()
	for part in R.best_split(dice, house)["parts"]:
		var what := ""
		if SPECIALS.has(part["kind"]):
			what = I18n.t(SPECIALS[part["kind"]])
		else:
			what = " ".join(PackedStringArray(range(part["n"]).map(func(_i: int) -> String: return str(part["face"]))))
		out.append("%s = %s" % [what, P.fmt(part["points"])])
	return " + ".join(out)


static func list(dice: Array) -> String:
	var sorted := dice.duplicate()
	sorted.sort()
	return " ".join(PackedStringArray(sorted.map(func(d: int) -> String: return str(d))))


## The hint in one sentence, with the number that decides it. `race` is the match.
static func hint(race: RefCounted, top: Dictionary) -> String:
	var said := {"dice": list(R.subset(race.dice, top["mask"])), "n": top["rest"], "points": P.fmt(top["total"])}
	if race.is_final():
		if top["bank"] > 0.0:
			return I18n.t("Bank {points}. That takes the lead.").format(said)
		said["times"] = roundi(top["roll"] * 100.0)
		if said["times"] == 0:
			return I18n.t("Keep {dice}, roll {n}. This works less than once in 100 times.").format(said)
		return I18n.t("Keep {dice}, roll {n}. This works {times} times in 100.").format(said)
	said["average"] = P.fmt(roundi(top["roll"] / 10.0) * 10)
	if top["bank"] >= top["roll"] and top["bank"] > 0.0:
		return I18n.t("Bank {points}. Rolling {n} more would bring {average} on average.").format(said)
	if top["total"] < race.needed():
		said["need"] = P.fmt(race.needed())
		return I18n.t("Keep {dice}, roll {n}. You need {need} to get on the board.").format(said)
	return I18n.t("Keep {dice}, roll {n}. On average {average}, banking gives {points}.").format(said)


static func rule_value(key: String, house: Dictionary) -> String:
	var v: Variant = house[key]
	match key:
		"last":
			return I18n.t("Yes") if v == 1 else I18n.t("No")
		"more":
			# How many times three alike; the same signs in every language.
			if v == "fixed":
				return "%s, %s, %s" % [P.fmt(1000), P.fmt(2000), P.fmt(3000)]
			return "\u00d72, \u00d73, \u00d74" if v == "add" else "\u00d72, \u00d74, \u00d78"
		"strikes":
			return I18n.t("No penalty") if v == 0 else P.fmt(-v)
		"open":
			return I18n.t("Any score") if v == 0 else P.fmt(v)
	return I18n.t("Nothing extra") if v == 0 else P.fmt(v)


static func rules_name(house: Dictionary) -> String:
	match R.preset_of(house):
		"table":
			return I18n.t("Table rules")
		"bonus":
			return I18n.t("Bonus rules")
	return I18n.t("Our own rules")
