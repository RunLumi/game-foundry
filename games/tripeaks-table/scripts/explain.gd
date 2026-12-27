extends RefCounted
## The words behind a hint: a card's name, and why the lit move is a good one.

const R = preload("res://scripts/rules.gd")
const Golf = preload("res://scripts/golf_rules.gd")
const I18n = preload("res://scripts/i18n.gd")
const SUIT_WORD := ["clubs", "diamonds", "hearts", "spades"]


static func rank_name(r: int) -> String:
	return I18n.t(R.RANK_WORD[r]) if R.RANK_WORD.has(r) else str(r + 1)


static func card_name(c: int) -> String:
	return I18n.t("%s of %s") % [rank_name(R.rank(c)), I18n.t(SUIT_WORD[R.suit(c)])]


## rules: rules.gd or golf_rules.gd. wins: the move is on a line that clears the table.
static func why(rules, st: Dictionary, m: Dictionary, wins: bool) -> String:
	var text := _move(rules, st, m, wins)
	return text + " " + I18n.t("This move is part of a way to win.") if wins else text


static func _move(rules, st: Dictionary, m: Dictionary, wins: bool) -> String:
	if m["t"] == "draw":
		if wins and rules.best_play(st) >= 0:
			return I18n.t("No play from here clears the table, so turn the stock first.")
		return I18n.t("Nothing open fits the pile card, so turn the next card from the stock.")
	var names := [card_name(st["tab"][m["i"]]), card_name(R.top(st))]
	if rules == Golf:
		if rules.uncovers(st, m["i"]) == 0:
			return I18n.t("The %s is next to the %s and clears its column.") % names
		return I18n.t("The %s is next to the %s and frees the card behind it.") % names
	match rules.uncovers(st, m["i"]):
		0:
			return I18n.t("The %s is next to the %s and keeps the pile going.") % names
		1:
			return I18n.t("The %s is next to the %s and turns one card face up.") % names
	return I18n.t("The %s is next to the %s and turns two cards face up.") % names
