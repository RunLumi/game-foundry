extends RefCounted
## What the status line says. Reads main.gd (`h`), changes nothing.

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")


static func move_note(h, mover: int, by_player: bool, taken: int, crowns: bool) -> String:
	var n := P.count(taken)
	if h.two_player:
		var dark := mover == R.DARK
		if crowns:
			return I18n.t("Dark crowned a king.") if dark else I18n.t("Light crowned a king.")
		if taken > 0:
			return (I18n.t("Dark took %s.") if dark else I18n.t("Light took %s.")) % n
	elif by_player:
		if crowns:
			return I18n.t("Crowned. Your king is free.")
		if taken > 0:
			return I18n.t("You took %s.") % n
	elif crowns:
		return I18n.t("%s crowned a king.") % P.name_of(h.opponent)
	elif taken > 0:
		return I18n.t("%s took %s.") % [P.name_of(h.opponent), n]
	if R.repeats(h.history) == 2:
		return I18n.t("Same position twice. A third time is a draw.")
	return ""


static func status(h) -> String:
	if h.over:
		return result_line(h)
	if h.ai_wait:
		return I18n.t(P.THINKING) % P.name_of(h.opponent)
	if h.note != "":
		return h.note
	var must: bool = h._can_play() and h.selected < 0 and h._jumps_available()
	if h.two_player:
		if h.to_move == R.DARK:
			return I18n.t("Dark: jump required.") if must else I18n.t("Dark to move.")
		return I18n.t("Light: jump required.") if must else I18n.t("Light to move.")
	return I18n.t(P.JUMP_STATUS) if must else I18n.t(P.YOUR_MOVE)


static func result_line(h) -> String:
	match h.result:
		"dark":
			return I18n.t("Dark wins.")
		"light":
			return I18n.t("Light wins.")
		"win":
			return I18n.t("You won.")
		"loss":
			return I18n.t("%s won this one.") % P.name_of(h.opponent)
	return I18n.t("A draw.")
