extends RefCounted
## The one line under the table, and the names of levels and results.

const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")
const COACH_STEPS := 3


static func level_name(level: int) -> String:
	return [I18n.t("Gentle"), I18n.t("Steady"), I18n.t("Sharp")][level]


static func level_note(level: int) -> String:
	return [I18n.t("Never knocks early and misses some chances."), I18n.t("Keeps cards that can still become groups."),
		I18n.t("Remembers the cards you took and knocks when it pays.")][level]


static func coach(step: int) -> String:
	return [I18n.t("Draw a card: tap the stock or the pile."), I18n.t("Tap a card to pick it, then Discard."),
		I18n.t("Make runs and sets. Knock at 10 or less.")][step]


static func result_line(res: Dictionary) -> String:
	var mine: bool = int(res.get("winner", -1)) == 0
	var pts: int = res.get("points", 0)
	match str(res.get("kind", "")):
		"draw":
			return I18n.t("Stock ran out. No score.")
		"gin":
			return I18n.t("Gin. You score %d.") % pts if mine else I18n.t("Computer went gin. It scores %d.") % pts
		"knock":
			return I18n.t("You knocked and score %d.") % pts if mine else I18n.t("Computer knocked. It scores %d.") % pts
		"undercut":
			return I18n.t("Undercut. You score %d.") % pts if mine else I18n.t("Undercut. Computer scores %d.") % pts
	return ""


static func status(host) -> String:
	var st: Dictionary = host.st
	if st["phase"] == "over":
		return result_line(st["result"])
	if host.busy:
		return I18n.t("Computer is thinking.")
	if host.note != "":
		return host.note
	if host.coach_step < COACH_STEPS:
		return coach(host.coach_step)
	if host.hint_card >= 0:
		return I18n.t("Try the lit card.")
	if host.hint_pile != "":
		return I18n.t("Try the lit pile.")
	if st["phase"] == "discard":
		if host.sel >= 0 and R.can_knock(st, 0, host.sel):
			return I18n.t("You can knock.")
		if host.sel < 0 and host.knock_ready() == 0:
			return I18n.t("You can go gin: pick a card.")
		if host.sel < 0 and host.knock_ready() > 0:
			return I18n.t("You can knock: pick a card.")
		return I18n.t("Choose a card to discard.")
	return I18n.t("Your turn: draw a card.")


static func end_title(res: Dictionary, match_win: int) -> String:
	if match_win == 0:
		return I18n.t("You win the game")
	if match_win == 1:
		return I18n.t("Computer wins the game")
	var mine: bool = int(res.get("winner", -1)) == 0
	match str(res.get("kind", "")):
		"gin":
			return I18n.t("Gin") if mine else I18n.t("Computer went gin")
		"knock":
			return I18n.t("You knocked") if mine else I18n.t("Computer knocked")
		"undercut":
			return I18n.t("You undercut the computer") if mine else I18n.t("Undercut")
	return I18n.t("Stock ran out")


## "You +13", "Computer +25" or "No score", for the two results of a swapped deal.
static func short_result(winner: int, points: int) -> String:
	if winner < 0:
		return I18n.t("No score")
	return "%s +%d" % [I18n.t("You") if winner == 0 else I18n.t("Computer"), points]
