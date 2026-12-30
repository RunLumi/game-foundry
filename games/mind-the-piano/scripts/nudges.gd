extends RefCounted
## Return nudges (DESIGN.md › Nudges). The rules (caps, quiet hours, back-off, rotation) live in
## foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
## {context} is the title of the open piece of music. English only, so other languages get none.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native
## LocalNotifications bridge, and this build does not. The lines below were written by the
## agent that built the game and have NOT been read by a person; AGENTS.md asks for that
## before any of them may be sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")

const OPEN_BOARD := [
	"The piano is where you left it. In the way.",
	"The sofa has not moved. It was never going to on its own.",
	"One room stands half cleared. The kettle can go on first.",
	"The armchair is still in the doorway. Nobody has sat in it.",
	"You had the bed halfway across. It is a good halfway.",
	"The tenants say take your time. The piano says nothing.",
	"The door is open and the piano is not through it. Yet.",
	"Your last move stands. So does the bookcase.",
	"The room kept its place, to the inch.",
	"A plant was moved twice and is over it. The piano waits.",
	"The van is parked and the street is quiet.",
	"The next bar of {context} is behind that furniture.",
	"Nothing has slid back. We checked.",
	"The corner by the door is free. That took you a while.",
	"There is a gap by the wall. You may remember why you left it.",
	"The lamp is still on. So to speak.",
	"Half a room is still a room. It is saved as you left it.",
	"The long table made it round the corner. The rest will.",
	"The foreman says: smallest piece first, then think again.",
	"{context} stops in the middle of a line. It can wait for you.",
]
const NEXT_BAR := [
	"{context} is short of a few bars. They are in the next rooms.",
	"The next room is smaller than it looks. They all are.",
	"That piano went out well. There is another upstairs.",
	"You left {context} on a good note. There are more.",
	"Another flat, another grand piano. People never learn.",
	"The next bar of {context} is one room away.",
	"The straps are dry and the van is empty.",
	"A new room, the same piano. It gets about.",
	"{context} sounds better the longer it gets.",
	"The next tenants own too many chairs. Come and see.",
	"Room service, of a kind: one piano to go out.",
	"One more room and the tune goes on.",
	"The neighbours asked what comes after that bar.",
	"The page has empty lines left. They keep.",
	"Somebody has put a sofa across the door again.",
	"There is a room next with a sensible gap in it.",
	"{context} has room for one more bar today.",
	"The piano is tuned. It is only badly parked.",
	"Next address: two pillars, one plant, one piano.",
	"The music stands open at your page.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved room has earned; {} when there is nothing real to say. `moved` is the number of
## moves in the open room, `done` how many bars of its piece are printed.
static func earned(moved: int, cleared: bool, title: String, done: int) -> Dictionary:
	if moved > 0 and not cleared:
		return {"type": "open_board", "context": title, "bank": OPEN_BOARD}
	if done > 0 and done < 10:
		return {"type": "next_bar", "context": title, "bank": NEXT_BAR}
	return {}


func offer(moved: int, cleared: bool, title: String, done: int, day: int) -> Dictionary:
	var e := earned(moved, cleared, title, done)
	if e.is_empty():
		return {"scheduled": false, "reason": "not_earned"}
	return scheduler.try_schedule(e["type"], e["context"], e["bank"], day)
