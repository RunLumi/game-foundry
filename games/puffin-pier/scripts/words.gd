extends RefCounted
## Every sentence the play screen says, as complete English sentences for I18n.t. Host is main.gd.

const I18n = preload("res://scripts/i18n.gd")
const Pier = preload("res://scripts/pier.gd")

## The birds' names are not translated.
const FOES := ["Pip", "Skerry", "Marlow", "Fern", "Old Tam"]
## The five stretches of the pier, from the shore to the light.
const TITLES := ["Boardwalk", "Bandstand", "Bell buoys", "Breakwater", "Lighthouse"]


static func foe(table: int) -> String:
	return FOES[Pier.stretch_of(table)]


static func title(h) -> String:
	if h.two():
		return I18n.t("Two players")
	return "%d · %s" % [int(h.data["table"]) + 1, foe(h.data["table"])]


static func sentence(h) -> String:
	var g: Array = h.sim.goals
	match h.phase:
		h.REPLAY:
			return I18n.t("The last goal, slowly.")
		h.OVER:
			return result(h)
	if h.said != "":
		return h.said
	if not h.view.live():
		if h.two():
			return I18n.t("One finger each, on your own half.") if not h.started() else I18n.t("%d–%d. Everything waits for you.") % g
		if h.started():
			return I18n.t("%d–%d. Everything waits for you.") % g
		if int(h.data["finished"]) == 0:
			return I18n.t("Put a finger on your puffin. Lift it and everything waits.")
		return I18n.t("%s is ready. Put a finger on your puffin.") % foe(h.data["table"])
	if h.sim.served == 0 and not h.two():
		return I18n.t("Your puck. Take as long as you like.")
	return I18n.t("First to %d goals. It is %d–%d.") % [h.to_win(), g[0], g[1]]


## `side` has just scored.
static func goal(h, side: int) -> String:
	var g: Array = h.sim.goals
	if h.two():
		return (I18n.t("Near side scores: %d–%d.") if side == 0 else I18n.t("Far side scores: %d–%d.")) % g
	if side == 0:
		return I18n.t("In! %d–%d.") % g
	return I18n.t("%s scores: %d–%d. Your puck.") % [foe(h.data["table"]), g[0], g[1]]


static func result(h) -> String:
	var g: Array = h.sim.goals
	if h.two():
		return (I18n.t("Near side wins %d–%d.") if g[0] > g[1] else I18n.t("Far side wins, %d–%d.")) % g
	if g[0] > g[1]:
		if h.first_lamp:
			return I18n.t("You win %d–%d. One more lamp on the pier.") % g
		return I18n.t("You win %d–%d, again.") % g
	if h.losses >= 2 and int(h.data["help_near"]) < 2:
		return I18n.t("%s wins, %d–%d. There is a helping hand in the menu.") % [foe(h.data["table"]), g[0], g[1]]
	return I18n.t("%s wins, %d–%d. Same table again?") % [foe(h.data["table"]), g[0], g[1]]
