extends RefCounted
## Every sentence the play screen says, as complete English sentences for I18n.t. Host is main.gd.

const I18n = preload("res://scripts/i18n.gd")
const Seat = preload("res://scripts/seat.gd")


static func name_of(h, seat: int) -> String:
	return I18n.t("You") if seat == 0 else Seat.NAMES[h.who[seat - 1]]


## "4 × 6": four sixes. Stays together on a line, and in the same order in Arabic and Hebrew.
static func times(count: int, face: int) -> String:
	var text := "%d\u00A0×\u00A0%d" % [count, face]
	return "\u2066" + text + "\u2069" if TranslationServer.get_locale().left(2) in ["ar", "he"] else text


static func sentence(h) -> String:
	var r = h.game
	if r.is_open():
		return _opened(h) + " " + _cost(h)
	if r.turn != 0:
		return I18n.t("%s is thinking.") % name_of(h, r.turn)
	var part: PackedStringArray = h.said.split(" ")
	match part[0]:
		"doubt":
			return I18n.t("This claim is right %d times in 100. Doubt it.") % int(part[1])
		"spot":
			return I18n.t("Exactly right %d times in 100: worth a try.") % int(part[1])
		"raise":
			return I18n.t("Your claim would be right %d times in 100.") % int(part[1])
		"steal":
			return I18n.t("The claim is probably right. Raise it a little: %d in 100.") % int(part[1])
	if r.claims.is_empty():
		return I18n.t("How many dice of one number are on the whole table?")
	var c: Array = r.claims[-1]
	if not r.can_raise():
		return I18n.t("%s claims everything there is.") % name_of(h, c[0])
	return I18n.t("%s says there are at least %s. Claim more, or doubt it.") % [name_of(h, c[0]), times(c[1], c[2])]


## What the mugs showed, and who had asked.
static func _opened(h) -> String:
	var r = h.game
	var n: int = r.result["actual"]
	var seen := times(n, r.claim()[1])
	var who := name_of(h, r.result["caller"])
	if r.result["kind"] == "spot":
		if n == r.claim()[0]:
			return I18n.t("Counted: exactly %s.") % seen
		return I18n.t("Counted: %s, not %d.") % [seen, r.claim()[0]]
	var asked: String = "" if r.result["caller"] == 0 else I18n.t("%s doubts it.") % who + " "
	if n < r.claim()[0]:
		return asked + I18n.t("Counted: only %s.") % seen
	return asked + I18n.t("Counted: %s, so it holds.") % seen


static func _cost(h) -> String:
	var r = h.game
	if r.is_over():
		return outcome(h)
	var losers: Array = r.result["losers"]
	if losers.size() > 1 or r.result["kind"] == "spot" and r.claim()[0] == r.result["actual"]:
		return I18n.t("%s keeps every die, the others lose one.") % name_of(h, r.result["caller"]) if r.result["caller"] != 0 else I18n.t("All others lose a die.")
	return I18n.t("You lose a die.") if losers[0] == 0 else I18n.t("%s loses a die.") % name_of(h, losers[0])


static func outcome(h) -> String:
	return I18n.t("You win the game.") if h.game.has_won() else I18n.t("You are out of dice.")


static func action(h) -> String:
	var r = h.game
	if r.is_over():
		return I18n.t("Next game") if h.data["seen"] else I18n.t("Result")
	return I18n.t("Next roll") if r.is_open() else I18n.t("Claim")


## The table in words, for screen readers: how many dice are under each mug or, once they are up, which.
static func table(h) -> String:
	var r = h.game
	var out: PackedStringArray = [] if r.is_open() else [I18n.t("How many dice are under a mug.").trim_suffix(".")]
	for s in range(1, r.seats):
		out.append("%s: %s" % [name_of(h, s), _list(r.dice(s)) if r.is_open() else str(r.rolled[s])])
	out.append(I18n.t("Your dice") + ": " + _list(r.dice(0)))
	if not r.claims.is_empty():
		out.append("%s: %s" % [name_of(h, r.claims[-1][0]), times(r.claims[-1][1], r.claims[-1][2])])
	return ". ".join(out)


static func _list(dice: Array) -> String:
	return "–" if dice.is_empty() else ", ".join(dice.map(func(d: int) -> String: return str(d)))
