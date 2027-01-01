extends RefCounted
## Return nudges (DESIGN.md › Nudges). The rules (caps, quiet hours, back-off, rotation) live in
## foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
## {context} is the board, for example Lodges 12. English only, so other languages get none.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native
## LocalNotifications bridge, and this build does not. The lines below were written by the
## agent that built the game and have NOT been read by a person; AGENTS.md asks for that
## before any of them may be sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const Boards = preload("res://scripts/boards.gd")

const OPEN_ROUND := [
	"{context} still has a wind in it. The curtains have noticed.",
	"Somewhere in {context} a door is being very quietly pushed by nothing at all.",
	"{context}: one screen short of peace and quiet.",
	"The wind in {context} has been round the house twice since you left.",
	"{context} is as you left it, apart from the papers on the table.",
	"A candle in {context} is leaning. It would rather not.",
	"{context}: the screens you stood are holding. The gaps are not.",
	"There is a room in {context} still counting its screens and coming up short.",
	"The wind in {context} has found the one line you left open. It always does.",
	"{context} has a corridor of air the cat refuses to cross.",
	"Nothing has been moved in {context}. The wind tried.",
	"{context}: two rooms are settled. The third has opinions.",
	"A screen is waiting in {context} for somebody to decide where it goes.",
	"The floor in {context} is still in one piece. So is the wind.",
	"{context} was left in the middle of a thought.",
	"In {context} the air goes straight through where a screen should stand.",
	"{context} is keeping your place, and a small gale.",
	"The numbers in {context} have not changed. They are patient. The wind is not.",
	"A feather in {context} is still in the air. It would like to land.",
	"{context}: the house is nearly still. Nearly is the windy part.",
]
const NEXT_ROUND := [
	"The next house has every window open. It can wait.",
	"Somewhere in this street there is a house you have not made still yet.",
	"The next house has exactly one way to be quiet. So had the last, and you found it.",
	"Rooms first, screens after. The next house has done its half.",
	"The floors are swept and the screens are stacked by the door. Over to you.",
	"The next house looks easy. Several houses have looked easy.",
	"Every room in the next house is sure its number is the important one.",
	"There is a house waiting that ends up quieter than it begins.",
	"A house is waiting. It has said nothing, but the shutters are banging.",
	"The next house has all the wind it needs and not one screen.",
	"Three rooms in a row is all the wind asks. The next house has plenty.",
	"One still house is one house nobody has to hold their hat in. There are others.",
	"The next house keeps its numbers where you cannot miss them.",
	"Walls, numbers, screens. The order is always the same and the answer never is.",
	"Nothing stands in the next house yet. That is the whole invitation.",
	"The last house is still quiet. The next has not been tried.",
	"The wind has moved next door. It does that.",
	"A house without screens is only a draught with a roof. It would like to be more.",
	"The screens are dusted. They are trying not to look expectant.",
	"Next door, a feather has been in the air since morning.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved game has earned; {} when there is nothing real to say. `unfinished` is a board
## with something standing on it, `finished` how many boards are done.
static func earned(unfinished: bool, title: String, finished: int) -> Dictionary:
	if unfinished:
		return {"type": "open_round", "context": title, "bank": OPEN_ROUND}
	if finished > 0 and finished < Boards.count():
		return {"type": "next_round", "context": title, "bank": NEXT_ROUND}
	return {}


func offer(unfinished: bool, title: String, finished: int, day: int) -> Dictionary:
	var e := earned(unfinished, title, finished)
	if e.is_empty():
		return {"scheduled": false, "reason": "not_earned"}
	return scheduler.try_schedule(e["type"], e["context"], e["bank"], day)
