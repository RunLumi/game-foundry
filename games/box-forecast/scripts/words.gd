extends RefCounted
## Every sentence the play screen says, as complete English sentences for I18n.t. Host is main.gd.

const I18n = preload("res://scripts/i18n.gd")
const Rules = preload("res://scripts/rules.gd")
const Box = preload("res://scripts/box.gd")
const Boards = preload("res://scripts/boards.gd")

const SAID := {
	"misfit": "That plate does not help to make %d.",
	"later": "Roll first.",
}


static func sentence(h) -> String:
	var b: Dictionary = h.box
	if h.over:
		return _end(h)
	if not h.hint.is_empty():
		return _hint(h)
	if Box.waiting(b):
		var sum := Box.total(b)
		if h.said == "misfit":
			return I18n.t(SAID["misfit"]) % sum
		if h.picked == 0:
			if b["turns"].size() == 1 and h.data["finished"] == 0:
				return I18n.t("Tap plates that add up to %d.") % sum
			return I18n.t("Put down %d.") % sum
		var have := Rules.points(h.picked)
		if have < sum:
			return I18n.t("%s. Still to go: %d.") % [added(h.picked), sum - have]
		if Rules.plates(h.picked).size() == 1:
			return I18n.t("That makes %d. You can change it until the next roll.") % sum
		return I18n.t("%s = %d. You can change it until the next roll.") % [added(h.picked), sum]
	if h.said == "later":
		return I18n.t(SAID["later"])
	if h.mode == "known":
		return I18n.t("All rolls are known. Shut the whole box.")
	if h.mode == "two" and h.match_points()[1].size() + h.match_points()[0].size() > 0:
		return score(h)
	return I18n.t("Roll the dice, then put down plates with the same total.")


static func _end(h) -> String:
	var b: Dictionary = h.box
	var left := Rules.points(Box.standing(b))
	if h.mode == "known":
		return I18n.t("The box is shut.") if left == 0 else I18n.t("Nothing makes %d now. Undo and try another way.") % Box.total(b)
	if h.mode == "two":
		return score(h)
	if left == 0:
		return I18n.t("The box is shut. Not one plate is left.")
	return I18n.t("Nothing makes %d. You leave %d, the harbour master %d with the same dice.") % [Box.total(b), left, h.master]


static func score(h) -> String:
	var p: Array = h.match_points()
	var sums := [_sum(p[0]), _sum(p[1])]
	if p[1].size() == h.Save.ROUNDS:
		if sums[0] == sums[1]:
			return I18n.t("A draw: %d points each.") % sums[0]
		var winner := 1 if sums[0] < sums[1] else 2
		return I18n.t("Player %d wins with %d points against %d.") % [winner, mini(sums[0], sums[1]), maxi(sums[0], sums[1])]
	return I18n.t("Player 1: %d points. Player 2: %d. Fewest wins.") % sums


static func _sum(list: Array) -> int:
	return list.reduce(func(a: int, b: int) -> int: return a + b, 0)


static func _hint(h) -> String:
	var k: Dictionary = h.hint
	if k["do"] == "dice":
		return I18n.t("One die is better here.") if k["dice"] == 1 else I18n.t("Two dice are better here.")
	if k["do"] == "back":
		return I18n.t("The box cannot be shut from here. Undo.")
	if k["level"] == 0:
		if h.mode == "known":
			return I18n.t("Ways to make %d: %d. Good ones: %d.") % [Box.total(h.box), k["ways"], k["safe"]]
		return I18n.t("Ways to make %d: %d.") % [Box.total(h.box), k["ways"]]
	# Two ways can be equally good, or differ by less than is shown: then none of them is called the best.
	if h.mode == "known" or k["next"] < 0.0 or I18n.one_decimal(k["forecast"]) == I18n.one_decimal(k["next"]):
		return I18n.t("Put down %s.") % added(k["plates"])
	return I18n.t("%s is best: forecast %s, the next best %s.") % [added(k["plates"]), I18n.one_decimal(k["forecast"]), I18n.one_decimal(k["next"])]


## 4 + 5
static func added(mask: int) -> String:
	return " + ".join(Rules.plates(mask).map(func(p: int) -> String: return str(p)))


static func place(h) -> String:
	match h.mode:
		"known":
			return "%s · %d" % [I18n.t(Boards.PARTS[Boards.part_of(h.data["board"])]), Boards.number(h.data["board"])]
		"two":
			return "%s · %d/%d" % [I18n.t("Player %d") % (h.player() + 1), h.round_no(), h.Save.ROUNDS]
	return I18n.t("Plates 1 to %d") % h.box["size"]


## What the big button does.
static func go(h) -> String:
	if h.over:
		match h.mode:
			"known":
				return I18n.t("Next box")
			"two":
				return I18n.t("New match") if h.match_points()[1].size() == h.Save.ROUNDS else I18n.t("Next player")
		return I18n.t("New box")
	if h.mode == "known":
		return I18n.t("Start") if h.box["turns"].is_empty() else I18n.t("Next roll")
	return I18n.t("Two dice") if h.one_allowed() else I18n.t("Roll")


## A plate in words, for screen readers.
static func plate(h, n: int) -> String:
	var bit := Rules.bit(n)
	var out: PackedStringArray = [I18n.t("Plate %d") % n]
	if not bit & h.up:
		out.append(I18n.t("down"))
	elif bit & h.picked:
		out[0] = I18n.t("%s, selected") % out[0]
	elif bit & h.fits:
		out.append(I18n.t("fits"))
	if bit & h.ring():
		out.append(I18n.t("Hint"))
	return ", ".join(out)


static func dial(h) -> String:
	if h.over or h.mode == "known":
		return "%s: %d" % [I18n.t("Left standing"), Rules.points(h.up)]
	return I18n.t("Forecast: about %d points will stay up.") % roundi(h.forecast())


## The dice, or all known rolls: past ones, this one, those to come.
static func well(h) -> String:
	if h.mode != "known":
		return tray(h)
	var now: int = h.box["turns"].size() - (1 if Box.waiting(h.box) else 0)
	var rolls: Array = h.box["rolls"]
	var list := func(part: Array) -> String: return ", ".join(part.map(func(r: int) -> String: return str(r)))
	var out: PackedStringArray = [I18n.t("Known rolls")]
	if now > 0:
		out.append("%s: %s" % [I18n.t("done"), list.call(rolls.slice(0, now))])
	if Box.waiting(h.box):
		out.append(tray(h))
		now += 1
	if now < rolls.size():
		out.append("%s: %s" % [I18n.t("Next roll"), list.call(rolls.slice(now))])
	return ". ".join(out)


static func tray(h) -> String:
	if not Box.waiting(h.box):
		return ""
	if h.mode == "known":
		return I18n.t("Rolled: %d") % Box.total(h.box)
	var p: Array[int] = h.Dice.pair(h.box["seed"], h.box["turns"].size() - 1)
	return I18n.t("Rolled: %d") % Box.total(h.box) + (" (%d + %d)" % p if int(h.box["turns"][-1][0]) == 2 else "")
