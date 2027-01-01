extends RefCounted
## Return nudges (DESIGN.md › Return nudges). The rules (caps, quiet hours, back-off, rotation) live in
## foundry/nudge_scheduler.gd; this file owns the two triggers and the lines. Both triggers are real state: a
## road left unfinished ({context} is its map, for example Long Furlong 7), or a parish with exactly one map
## left without a finished road ({context} is the parish). A line says nothing about the road that the
## trigger does not know; the cows and the clerk are the clerk's own business.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native LocalNotifications
## bridge, and this build does not. The lines below were written by the agent that built the game and have
## NOT been read by a person; AGENTS.md asks for that before any of them may be sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const Parish = preload("res://scripts/parish.gd")
const I18n = preload("res://scripts/i18n.gd")

const OPEN_ROAD := [
	"The road at {context} is not finished. The cows have noticed.",
	"{context}: lane begun, lane not finished. Entered in the book as such.",
	"A cart is standing at {context}, waiting for the rest of the road.",
	"At {context} the lane gets so far and then thinks better of it.",
	"There is chalk at {context} and there is grass, and not yet enough of the first.",
	"Nobody has complained about the road at {context}. Nobody can get home by it either.",
	"The milestones at {context} are still waiting to be proved right.",
	"{context}: the surveyor left the chalk in the grass. It is still there.",
	"The fields at {context} have been told a road is coming. They are still listening.",
	"The hedger at {context} asks which gap is to be the gate, when there is a moment.",
	"{context} is as it was left. Fields are patient.",
	"A road that stops at {context} is, for the record, a path.",
	"The lane at {context} does not yet come home.",
	"At {context} the chalk is still beside the map. The posts have no opinion.",
	"{context}: part of a road. The parish has had worse.",
	"Somebody has been walking the unfinished lane at {context} to see where it goes.",
	"The minute book has a blank line under {context}.",
	"{context} still wants its way home. No date was set.",
	"A pheasant is walking the road at {context}, as far as it goes.",
	"The rain has not washed the chalk off {context}. It is all still there.",
	"At {context} the road is begun. The parish has written 'begun' and left room.",
	"{context}: unfinished. The clerk has underlined it once, lightly.",
]
const LAST_MAP := [
	"{context} has one field map left without its road. Twenty-nine have theirs.",
	"One map to go in {context}. The parish council has been told to expect nothing.",
	"{context}: twenty-nine roads, and one map of open country.",
	"There is one corner of {context} a cart still cannot get round.",
	"The clerk has ruled twenty-nine lines under {context} and left space for one.",
	"{context} is nearly all lanes now. One map is holding out.",
	"One field map in {context} has kept its grass. It is not boasting.",
	"Twenty-nine carts have come home in {context}. The thirtieth is still out.",
	"The last map of {context} is on the table, face up.",
	"{context} wants one more road, and then the book can be shut on it.",
	"Somebody asked how {context} is getting on. Twenty-nine of thirty, they were told.",
	"One map left in {context}. It is not necessarily the hard one.",
	"The hedges of {context} are all accounted for except on one sheet.",
	"{context}: one sheet is not finished. The chalk is where you left it.",
	"A single map of {context} has posts, hedges and no road home.",
	"In {context} the milestones on one map are still waiting to be proved.",
	"Thirty maps were drawn for {context}. One is still only a map.",
	"{context} is one road short of a full parish.",
	"The last cart in {context} is loaded and in no particular rush.",
	"One more ring and {context} is done. The clerk has sharpened a pencil.",
	"{context} has twenty-nine ways home and room for another.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications")


## The parish, in the player's language, in which exactly one map has no finished road; "" when there is none.
static func last_left(data: Dictionary) -> String:
	for p in Parish.PARISHES.size():
		var finished := 0
		for k in Parish.EACH:
			if data["done"].has(str(p * Parish.EACH + k)):
				finished += 1
		if finished == Parish.EACH - 1:
			return I18n.t(Parish.PARISHES[p])
	return ""


## Which nudge the saved game has earned; {} when there is nothing real to say. `unfinished` is an open map
## with a stretch laid and no finished road, `title` its name; `parish_left` is last_left().
static func earned(unfinished: bool, title: String, parish_left: String) -> Dictionary:
	if unfinished:
		return {"type": "open_road", "context": title, "bank": OPEN_ROAD}
	if parish_left != "":
		return {"type": "last_map", "context": parish_left, "bank": LAST_MAP}
	return {}


## The lines of a bank in the player's language.
static func spoken(bank: Array) -> Array:
	return bank.map(func(l: String) -> String: return I18n.t(l))


func offer(unfinished: bool, title: String, parish_left: String, day: int) -> Dictionary:
	var e := earned(unfinished, title, parish_left)
	if e.is_empty():
		return {"scheduled": false, "reason": "not_earned"}
	return scheduler.try_schedule(e["type"], e["context"], spoken(e["bank"]), day)
