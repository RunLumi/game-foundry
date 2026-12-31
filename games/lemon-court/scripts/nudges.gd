extends RefCounted
## Return nudges (DESIGN.md › Nudges). The rules (caps, quiet hours, back-off, rotation) live in
## foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
## {context} is the name of the first player at the table. English only, so other languages get none.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native
## LocalNotifications bridge, and this build does not. The lines below were written by the
## agent that built the game and have NOT been read by a person; AGENTS.md asks for that
## before any of them may be sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")

const OPEN_ROUND := [
	"{context} has counted your tiles twice. From the back, so it told nobody anything.",
	"It is your turn. It has been your turn for a while. Nobody minds.",
	"The table is as you left it. A leaf fell on the 7 and was removed.",
	"{context} looked at the bag. The bag looked back.",
	"There is a lemon somewhere in this round. We are not saying where.",
	"Your tiles are still sorted. It is a good feeling, even for the tiles.",
	"{context} says it can wait, and has lain down.",
	"Somebody moved a chair. The 11 did not notice.",
	"The shade has reached your side of the table.",
	"One of your groups has been admired by a passing beetle.",
	"{context} is practicing a face that gives nothing away.",
	"The runs are holding hands. The sets are holding on.",
	"A 5 in the middle of a run asked if anybody needed it elsewhere.",
	"The bag is lighter than it was. So is the evening.",
	"{context} would like it noted that nobody touched your rack.",
	"Two of your tiles are neighbors in color and do not know it yet.",
	"It rained for a minute. We put a plate over the 13.",
	"The table is quiet. You can hear a lemon thinking.",
	"Your move is wherever you left it, probably between the 4 and the 6.",
	"{context} ate a leaf and is pretending it was a decision.",
]
const NEXT_ROUND := [
	"The bag has been shaken. It sounds like tiles.",
	"{context} has kept a chair free. It is the one with the good shade.",
	"All 106 tiles are face down and saying nothing.",
	"The last round has been swept off the table, except for one crumb.",
	"Somebody washed the lemons. They are ready.",
	"{context} claims to have learned something. We will see.",
	"A fresh bag, an old table, the usual company.",
	"The 13s have asked to be drawn earlier this time.",
	"There is a new round in the bag. It is always in the bag.",
	"The courtyard cat is awake, which is rare, and wants to play.",
	"Nobody has begun without you. {context} thought about it.",
	"The tiles have dried in the sun and click nicely.",
	"One round takes about as long as a pot of coffee gets cold.",
	"The table wobbles a little. We put a folded napkin under it.",
	"{context} has been sorting by color. It may be a phase.",
	"The bag was mixed once, and well. After that it is up to you.",
	"A green 8 rolled under the bench. We have it back.",
	"There are two lemons in every bag. That is all the advice we have.",
	"The evening light is on the table now. So are no tiles yet.",
	"{context} waved. It might have been a fly.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved game has earned; {} when there is nothing real to say. `unfinished` is a round in
## which the player has laid tiles, `finished` how many rounds have been played.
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
