extends RefCounted
## Return nudges (DESIGN.md › Nudges). The rules (caps, quiet hours, back-off, rotation) live in
## foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
## {context} is the board, for example Postcards 12. English only, so other languages get none.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native
## LocalNotifications bridge, and this build does not. The lines below were written by the
## agent that built the game and have NOT been read by a person; AGENTS.md asks for that
## before any of them may be sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")

const OPEN_ROUND := [
	"{context} is half covered. The cork is showing, and it knows.",
	"One pin in {context} is holding nothing at all. It is being very brave about it.",
	"{context}: a paper has been left with only half of itself.",
	"The board at {context} is as you left it. Nobody has tidied. Nobody dares.",
	"There is a gap in {context} exactly the shape of your next idea.",
	"A pin in {context} has been waiting for its other half since you went.",
	"{context} still has bare cork in one corner. It is the corner you suspected.",
	"Somewhere on {context}, two squares want the same pin. Only one of them is right.",
	"The papers on {context} have not moved. Paper is patient like that.",
	"{context}: some pins are done and the rest are sulking.",
	"Half a turn from finished, give or take, at {context}.",
	"The pins in {context} are holding on. That is their whole job.",
	"{context} has one square nobody has claimed. The pins are pretending not to look.",
	"A draught went through and {context} is still all there. Good pins.",
	"The loose piece on {context} is still loose. It has made its peace with that.",
	"{context} was left in the middle of a thought.",
	"At {context} a paper is waiting for the square that makes it whole.",
	"The board at {context} is keeping your place.",
	"Nothing has fallen off {context}. The rest is up to you.",
	"{context}: the cork would like to be covered before anyone sees it like this.",
]
const NEXT_ROUND := [
	"A fresh board is up. The pins are in and the paper is not.",
	"Somebody has pinned up a new board. No paper yet, just opinions.",
	"New pins today, in places that look wrong at first.",
	"There is a pin on a corner in the next one. Corners are the interesting ones.",
	"The next board has a long thin paper in it somewhere. That is all we are saying.",
	"Bare cork, a handful of pins, no hurry.",
	"The next board looks easy. Several boards have looked easy.",
	"A pin sits right at the edge of the next board. Its paper cannot be large.",
	"Six colours of paper are cut and ready. The scissors had a good day.",
	"The next one can be covered in exactly one way. So could the last, and you found it.",
	"A new board, and every pin on it is sure it is the important one.",
	"Two pins on the next board stand very close together. One of them will have to be modest.",
	"The cork has been brushed. The pins are straight. Over to you.",
	"Next board: a pin in the very middle, looking pleased with itself.",
	"There is a board waiting that turns out tidier than it begins.",
	"A board with a pin on a line between two squares. It starts two squares ahead of the rest.",
	"The paper drawer is full again.",
	"The next board has room for one big paper. Finding where is the puzzle.",
	"Pins first, paper after. The next board has done its half.",
	"A new board went up while you were out. It has not said a word.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved game has earned; {} when there is nothing real to say. `unfinished` is a board
## with paper on it, `finished` how many boards are done.
static func earned(unfinished: bool, title: String, finished: int) -> Dictionary:
	if unfinished:
		return {"type": "open_round", "context": title, "bank": OPEN_ROUND}
	if finished > 0:
		return {"type": "next_round", "context": title, "bank": NEXT_ROUND}
	return {}


func offer(unfinished: bool, title: String, finished: int, day: int) -> Dictionary:
	var e := earned(unfinished, title, finished)
	if e.is_empty():
		return {"scheduled": false, "reason": "not_earned"}
	return scheduler.try_schedule(e["type"], e["context"], e["bank"], day)
