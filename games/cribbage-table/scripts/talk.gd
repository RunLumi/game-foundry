extends RefCounted
## What the game says: the one line under the table, and the hint with its reason.

const R = preload("res://scripts/rules.gd")
const Thinking = preload("res://scripts/thinking.gd")
const I18n = preload("res://scripts/i18n.gd")


## {cards, why} for the choice in front of you, from what you can see.
static func advice(host) -> Dictionary:
	if host.phase == "discard":
		var t: Dictionary = Thinking.throws(host.hands[0], host.dealer == 0)[0]
		var pair: Array = t["throw"]
		var text := I18n.t("The four cards you keep count %s on average. The two you throw are worth about %s in your crib.") if host.dealer == 0 \
			else I18n.t("The four cards you keep count %s on average. The two you throw are worth about %s in the computer's crib.")
		return {"cards": pair.duplicate(), "why": two_cards(pair) + ". " + text % ["%.1f" % t["hand"], "%.1f" % t["crib"]]}
	var c: Dictionary = Thinking.choose(host.hands[0], host.seq, host.total, host.seen_by(0), host.hands[1].size())
	return {"cards": [c["card"]], "why": R.name_card(c["card"]) + ". " + reason(c["code"], c["pts"])}


static func two_cards(pair: Array) -> String:
	return I18n.t("%s and %s") % [R.name_card(pair[0]), R.name_card(pair[1])]


static func reason(code: String, pts: int) -> String:
	match code:
		"only":
			return I18n.t("The only card that fits.")
		"points":
			return I18n.t("It scores %d now.") % pts
		"low_lead":
			return I18n.t("A low lead: the next card cannot make fifteen.")
		"off":
			return I18n.t("It keeps the count off 5 and 21, where a ten would score.")
	return I18n.t("The card least likely to give points away.")


## The latest events that fit the two lines of the status, the last one always.
static func _latest(host, news: Array) -> String:
	for n in range(mini(3, news.size()), 1, -1):
		var text := _join(news.slice(-n))
		if _fits(host.hud.status, text):
			return text
	return news[-1]


static func _fits(l: Label, text: String) -> bool:
	var f := l.get_theme_font("font")
	var px := 16  # the smallest size the line steps down to
	return l.size.x > 1.0 and f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, l.size.x - 4.0, px).y <= f.get_height(px) * 2.2


## Events in one line: a sentence ends itself, anything shorter gets a dot between.
static func _join(news: Array) -> String:
	var out := ""
	for n in news:
		out += n if out == "" else (" " if out.ends_with(".") else " · ") + n
	return out


static func status(host) -> String:
	if host.phase == "finished":
		var end := I18n.t("You won") if host.winner() == 0 else I18n.t("Computer won")
		return " ".join(PackedStringArray([end + " %d–%d" % [host.scores[host.winner()], host.scores[1 - host.winner()]]] + host.news))
	if host.coach_step == 0 and host.phase == "discard" and host.news.is_empty():
		return I18n.t("Choose two cards for your crib.") if host.dealer == 0 else I18n.t("Choose two cards for the computer's crib.")
	if host.coach_step == 1 and host.phase == "peg" and host.turn == 0 and host.news.size() < 2:
		return I18n.t("Play a card. Fifteen and 31 score 2.")
	if host.coach_step == 2 and host.phase == "counted":
		return I18n.t("Every point is counted for you.")
	if host.my_turn() and (host.hinted or host.teach):
		var cards: Array = host.selected if host.hinted and not host.selected.is_empty() else advice(host)["cards"]
		var line := I18n.t("Hint: %s.") % (R.name_card(cards[0]) if cards.size() == 1 else two_cards(cards))
		return _latest(host, host.news + [line])
	if not host.news.is_empty():
		return _latest(host, host.news)
	if host.phase == "discard":
		return I18n.t("Two cards for your crib.") if host.dealer == 0 else I18n.t("Two cards for the computer's crib.")
	return I18n.t("Your turn.") if host.phase == "peg" else ""
