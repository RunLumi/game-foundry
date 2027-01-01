extends RefCounted
## Every sentence the play screen says, as complete English sentences for I18n.t. Host is main.gd.
## Numbers stand after a colon, so no sentence needs a plural.

const I18n = preload("res://scripts/i18n.gd")
const Houses = preload("res://scripts/houses.gd")
const Save = preload("res://scripts/save.gd")

const FIRST := "Press a window. It switches, and so do the windows right next to it."
const SECOND := "Close every shutter, and the house can sleep."
const COUNT := "Presses: %d. Fewest possible: %d."
const GOODNIGHT_FEWEST := "Goodnight. Nobody could do it in fewer presses."
const GOODNIGHT := "Goodnight. Presses: %d. Fewest possible: %d."
const GOODNIGHT_HELPED := "Goodnight. The hint pressed a window for you."
const HINT := "Presses still needed: %d. This window is one of them."
const HINT_BACK := "This window is better left alone. Press it again to take the press back."


static func sentence(h) -> String:
	if h.solved:
		match int(h.data["done"].get(str(h.index), 0)) if h.last_grade == 0 else h.last_grade:
			Save.FEWEST:
				return I18n.t(GOODNIGHT_FEWEST)
			Save.HELPED:
				return I18n.t(GOODNIGHT_HELPED)
		return I18n.t(GOODNIGHT) % [h.presses, h.house["par"]]
	if h.ring >= 0:
		if h.pressed >> h.ring & 1:
			return I18n.t(HINT_BACK)
		return I18n.t(HINT) % h.ring_left
	if h.presses == 0 and h.index == 0:
		return I18n.t(FIRST)
	if h.presses == 0 and h.index in [1, 2]:
		return I18n.t(SECOND)
	return I18n.t(COUNT) % [h.presses, h.house["par"]]


## "Mill Street · 7"
static func place(i: int) -> String:
	return "%s · %d" % [I18n.t(Houses.STREETS[Houses.street_of(i)]), Houses.number(i)]


## A window in words, for screen readers.
static func window(h, i: int) -> String:
	var c: Vector2i = h.house["front"]["cells"][i]
	var out: PackedStringArray = [I18n.t("Row %d, column %d") % [c.y + 1, c.x + 1]]
	out.append(I18n.t("light on") if h.lit >> i & 1 else I18n.t("shutters closed"))
	if h.pressed >> i & 1:
		out.append(I18n.t("pressed"))
	if h.ring == i:
		out.append(I18n.t("the hint points here"))
	return ", ".join(out)


## How a house stands, for the list of all houses.
static func standing(how: int) -> String:
	match how:
		Save.FEWEST:
			return I18n.t("asleep, in the fewest presses")
		Save.ALONE, Save.HELPED:
			return I18n.t("asleep")
	return I18n.t("lights on")
