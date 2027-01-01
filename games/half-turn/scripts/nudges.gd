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
const Boards = preload("res://scripts/boards.gd")

const OPEN_ROUND := [
	"{context} is half covered. The cork is showing, and it knows.",
	"Some pin in {context} is holding less than it could. It is being very brave about it.",
	"{context}: a paper has been left with only half of itself.",
	"The board at {context} is as you left it. Nobody has tidied. Nobody dares.",
	"There is a gap in {context} exactly the shape of your next idea.",
	"A pin in {context} has been waiting for its other half since you went.",
	"{context} still has bare cork showing. It is where you suspected.",
	"Somewhere on {context}, two pins want the same square. Only one of them is right.",
	"The papers on {context} have not moved. Paper is patient like that.",
	"{context}: the pins that have paper are not mentioning it to the others.",
	"Half a turn from finished, give or take, at {context}.",
	"The pins in {context} are holding on. That is their whole job.",
	"{context} has squares nobody has claimed. The pins are pretending not to look.",
	"A draught went through and {context} is still all there. Good pins.",
	"{context} is waiting exactly as you left it, loose ends and all.",
	"{context} was left in the middle of a thought.",
	"At {context} a paper is waiting for the square that makes it whole.",
	"The board at {context} is keeping your place.",
	"Nothing has fallen off {context}. The rest is up to you.",
	"{context}: the cork would like to be covered before anyone sees it like this.",
]
const NEXT_ROUND := [
	"The next board is bare cork and a handful of pins. It can wait.",
	"Somewhere in this box of pins there is a board you have not covered yet.",
	"The next one can be covered in exactly one way. So could the last, and you found it.",
	"Pins first, paper after. The next board has done its half.",
	"The cork has been brushed. The pins are straight. Over to you.",
	"Six colours of paper are cut and ready. The scissors had a good day.",
	"The next board looks easy. Several boards have looked easy.",
	"Every pin on the next board is sure it is the important one.",
	"The paper drawer is full again.",
	"There is a board waiting that turns out tidier than it begins.",
	"A board is waiting. It has not said a word.",
	"The next board has as many pins as it needs and not one paper.",
	"Half a turn is not much to ask. The next board asks it of every paper.",
	"The pins are in. They are trying not to look expectant.",
	"One board done is one board nobody has to tidy. There are others.",
	"The next board keeps its pins where you cannot miss them.",
	"Cork, pins, paper. The order is always the same and the answer never is.",
	"Nothing is pinned up on the next one yet. That is the whole invitation.",
	"The last board still fits. The next has not been tried.",
	"A board without paper is only a board. It would like to be more.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved game has earned; {} when there is nothing real to say. `unfinished` is a board
## with paper on it, `finished` how many boards are done.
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
