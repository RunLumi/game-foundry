extends RefCounted
## The sentences of the play screen, in the player's language. Static; `g` is main.gd.

const R = preload("res://scripts/rules.gd")
const Ai = preload("res://scripts/ai.gd")
const P = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")

## Row labels for the card where the full name is too long for a narrow column. A "short|" key
## reads as its English text until a language gives its own.
const SHORT := {
	"three_kind": "short|3 of a kind", "four_kind": "short|4 of a kind", "full_house": "short|Full house",
	"small_straight": "short|Sm. straight", "large_straight": "short|Lg. straight",
	"one_pair": "short|One pair", "two_pairs": "short|Two pairs", "chance": "short|Chance",
	"ones": "short|Ones", "twos": "short|Twos", "threes": "short|Threes", "fours": "short|Fours",
	"fives": "short|Fives", "sixes": "short|Sixes", "yatzy": "short|Yatzy",
}


static func box(id: String) -> String:
	return I18n.t(R.box_name(id))


static func short(id: String) -> String:
	return I18n.t(SHORT.get(id, R.box_name(id)))


## The standard names follow the language, a typed one stays.
static func player(g: Control, i: int) -> String:
	if g.mode != P.MODE_PASS:
		return I18n.t("You") if i == 0 else I18n.t("Maren")
	return I18n.t("Player %d") % (i + 1) if g.names[i] == "Player %d" % (i + 1) else String(g.names[i])


## The one status line under the keys: where the turn stands, never a rule. Rules live behind "?".
static func status(g: Control) -> String:
	if not g.advice.is_empty():
		return hint(g)
	if g.note != "":
		return g.note
	if g.is_over():
		return I18n.t("Game over.")
	if g.maren_on:
		return I18n.t("Maren is playing")
	if g.dice.is_empty():
		return I18n.t("%s: ready to roll.") % player(g, g.turn) if g.mode == P.MODE_PASS else I18n.t("Ready to roll.")
	return I18n.t("Rolls left: %d") % (3 - g.rolls)


static func hint(g: Control) -> String:
	if g.advises_box():
		return I18n.t("Take this box: %s") % box(g.advice["box"])
	return I18n.t("Roll all five again.") if int(g.advice["keep"]) == 0 else I18n.t("Keep the marked dice.")


## Why the last hint, or why a box is underlined when there is no hint. "" without live dice.
static func why(g: Control) -> String:
	if not g.is_live():
		return ""
	if not g.advice.is_empty():
		return _why_box(g) if g.advises_box() else _why_dice(g)
	var card: Dictionary = g.cards[g.turn]
	var id: String = g.card_view.most_points(card, g.dice)
	if id == "":
		return I18n.t("Every open box gives zero with these dice, so none is underlined.")
	return I18n.t("Underlined: %s, %d points, the most you can take now. The hint thinks further ahead.") % [
		box(id), R.gain(g.style, id, g.dice, card)]


static func _why_box(g: Control) -> String:
	return I18n.t("%s: %d points now. An average turn makes about %d there.") % [
		box(g.advice["box"]), int(g.advice["gain"]), int(g.advice["par"])]


static func _why_dice(g: Control) -> String:
	var line := I18n.t("Counting every way the next rolls can fall, this does best for your card on average.")
	if String(g.advice["aim"]) != "" and int(g.advice["aim_pct"]) > 0:
		line += " " + I18n.t("Likeliest box: %s, %d times in 100.") % [box(g.advice["aim"]), int(g.advice["aim_pct"])]
	return line


static func why_not(g: Control, id: String) -> String:
	var card: Dictionary = g.cards[g.turn]
	if not card.has(id) and R.extra_yatzy(g.style, g.dice, card):
		var must: String = R.FACES[R.top_face(g.dice) - 1]
		return I18n.t("Extra Yatzy: choose a lower box.") if card.has(must) else I18n.t("Extra Yatzy. Take this box: %s") % box(must)
	return I18n.t("%s: already filled") % box(id)
