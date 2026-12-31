extends RefCounted
## Every sentence the play screen says, as complete English sentences for I18n.t. Host is main.gd.

const I18n = preload("res://scripts/i18n.gd")
const Seat = preload("res://scripts/seat.gd")


static func name_of(h, seat: int) -> String:
	return I18n.t("You") if seat == 0 else Seat.NAMES[h.who[seat - 1]]


static func sentence(h) -> String:
	var r = h.game
	if r.is_over():
		return outcome(h)
	if r.turn != 0:
		return I18n.t("%s is thinking.") % name_of(h, r.turn) if h.said == "" else _event(h)
	match h.said:
		"hint":
			return I18n.t("The ringed tiles can go: %d. Press again to lay them.") % h.hinted.size()
		"no_hint":
			if not r.opened[0] and r.first > 0:
				return I18n.t("Your first play must add up to %d, from your own tiles.") % r.first  # there may be a smaller group
			return I18n.t("Nothing fits. Take a tile.") if r.left() > 0 else I18n.t("Nothing fits. Pass.")
		"look":
			return I18n.t("You could lay a tile. Take one anyway?")
		"locked":
			return I18n.t("Your first play must add up to %d, from your own tiles.") % r.first
		"group":
			return I18n.t("The dashed group is not finished.")
		"none":
			return I18n.t("Lay at least one of your own tiles.")
		"first":
			return I18n.t("Your first play must add up to %d. This is %d.") % [r.first, h.laid_sum()]
		"laid":
			return I18n.t("Laid for you. Press Done, or take it back.")
	if not h.chosen.is_empty():
		return I18n.t("Tap a group to add, or the empty table.") if not r.table.is_empty() or not h.work.is_empty() else I18n.t("Tap the table to lay them there.")
	if h.has_changed():
		if not r.opened[0] and h.laid_sum() < r.first:
			return I18n.t("Your first play must add up to %d. This is %d.") % [r.first, h.laid_sum()]
		return I18n.t("Press Done when you are finished.")
	if h.said.begins_with("laid ") or h.said.begins_with("took ") or h.said.begins_with("pass "):
		return _event(h) + " " + I18n.t("Your turn.")
	if not r.opened[0] and r.first > 0:
		return I18n.t("Choose three or more tiles that go together, worth %d or more.") % r.first
	return I18n.t("Your turn.")


## What somebody else has just done. `said` is "laid <seat> <tiles>", "took <seat>" or "pass <seat>".
static func _event(h) -> String:
	var part: PackedStringArray = h.said.split(" ")
	if part.size() < 2 or not part[1].is_valid_int():
		return I18n.t("Your turn.")
	var who := name_of(h, int(part[1]))
	match part[0]:
		"laid":
			return I18n.t("%s laid tiles: %d.") % [who, int(part[2])]
		"took":
			return I18n.t("%s took a tile.") % who
	return I18n.t("%s passed.") % who


static func outcome(h) -> String:
	var r = h.game
	if r.winners == [0]:
		return I18n.t("You are out. The round is yours.") if not r.by_block else I18n.t("Nobody can go on. You hold the least.")
	if r.by_block:
		return I18n.t("Nobody can go on. The lowest hand wins.")
	return I18n.t("%s is out. The round is over.") % name_of(h, r.winners[0])


static func action(h) -> String:
	if h.game.is_over():
		return I18n.t("Next round") if h.data["seen"] else I18n.t("Points")
	if h.game.turn != 0:
		return I18n.t("Please wait")
	if h.has_changed():
		return I18n.t("Take it all back") if h.stuck else I18n.t("Done")
	return I18n.t("Take a tile") if h.game.left() > 0 else I18n.t("Pass")
