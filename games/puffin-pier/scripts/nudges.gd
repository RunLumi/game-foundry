extends RefCounted
## Return nudges (DESIGN.md › Nudges). The rules (caps, quiet hours, back-off, rotation) live in
## foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
## {context} is the name of the bird at the open table. English only, so other languages get none.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native
## LocalNotifications bridge, and this build does not. The lines below were written by the
## agent that built the game and have NOT been read by a person; AGENTS.md asks for that
## before any of them may be sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")

const OPEN_GAME := [
	"{context} has not moved since you left. Very sporting.",
	"The puck is where you left it. We put a crab on guard.",
	"Your rally is still hanging in the air. Literally: it is that sort of table.",
	"{context} is using the break to tidy one feather.",
	"Half a game is waiting on the pier. The tide has been twice.",
	"The score stands. So does {context}, on one foot.",
	"Nobody has touched your puck. A gull asked.",
	"{context} would like it known that waiting is no trouble.",
	"The air is still on under your table. It hums a bit.",
	"You stopped in the middle of a good one.",
	"The lamps on the rail have kept your score.",
	"A visitor asked who was winning. We said it was early.",
	"{context} has learned nothing while you were out. Checked.",
	"Your puffin is standing where you left it, facing the right way.",
	"The game kept its place, to the width of a feather.",
	"Somebody leaned on the table. The puck did not mind.",
	"Fog on the pier, clear over the table. Your puck.",
	"{context} has eaten. You have the advantage.",
	"The rope down the middle is dry again. Carry on when you like.",
	"One finger, and it all starts moving where it stopped.",
]
const NEXT_LAMP := [
	"One lamp on this stretch is still out. {context} says it is the bulb.",
	"The puffins on the boardwalk saved a place by the next lamp.",
	"{context} has polished the next table. With a wing, but still.",
	"There is a table further along with a post in an awkward place.",
	"The visitors want to see another one. They brought sardines.",
	"The next lamp is out and somebody keeps walking into the bench.",
	"{context} has been practising the bank shot. It mostly hits the bench.",
	"A quiet evening on the pier, and a free table.",
	"The lamp string looks good. It has a gap like a missing tooth.",
	"{context} lost politely. The next table may go otherwise.",
	"The boardwalk is a little darker past your last lamp.",
	"Another puffin is waiting to be a spectator. It needs a win to look at.",
	"The next table along is only slightly unfair, and to both of you.",
	"{context} asked for a rematch and then pretended not to have.",
	"Wind from the west, puck from the left. A table is free.",
	"There is a new scratch on the next table. {context} knows nothing.",
	"Your lit lamps can be seen from the ferry. One more would help.",
	"The keeper says the far lamps are for whoever gets there.",
	"The next puck has a fish on it. They all do.",
	"{context} has warmed up. It took three stretches and a biscuit.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved game has earned; {} when there is nothing real to say. `unfinished` is a game
## in progress, `lamps` how many of this stretch's six are lit.
static func earned(unfinished: bool, foe: String, lamps: int) -> Dictionary:
	if unfinished:
		return {"type": "open_game", "context": foe, "bank": OPEN_GAME}
	if lamps > 0 and lamps < 6:
		return {"type": "next_lamp", "context": foe, "bank": NEXT_LAMP}
	return {}


func offer(unfinished: bool, foe: String, lamps: int, day: int) -> Dictionary:
	var e := earned(unfinished, foe, lamps)
	if e.is_empty():
		return {"scheduled": false, "reason": "not_earned"}
	return scheduler.try_schedule(e["type"], e["context"], e["bank"], day)
