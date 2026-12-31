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
	"{context} has not looked under your mug. {context} would like that noted.",
	"Your dice are still under the mug. They have not discussed anything.",
	"The last claim is still on the table and getting no smaller.",
	"It is your turn. The kettle has boiled twice since.",
	"{context} measured the table while waiting. It is also smaller than people say.",
	"Somebody said seven. Nobody has said anything since.",
	"Under one of these mugs there is a four. That is all we can say.",
	"The tide came in, had a look at your dice, and went out again.",
	"{context} is keeping a straight face. It is starting to ache.",
	"A gull walked across the roof. Everybody pretended to know why.",
	"The fish on the board is waiting to hear if it exists.",
	"Your mug has a chip on the rim. Your dice are fine.",
	"{context} would have doubted it by now, but nobody asked.",
	"Five dice, one mug, and nobody looking at the clock.",
	"The rope on the wall has been coiled again. It passes the time.",
	"Somewhere between three and nine lies the truth. Your move.",
	"{context} coughed. It may have meant something.",
	"The lamp is still on in the hut, and so is the game.",
	"Nobody has lifted a mug. We counted.",
	"The claim was large when you left. It has been told twice more.",
]
const NEXT_ROUND := [
	"The mugs are washed and upside down.",
	"{context} caught something yesterday. The size depends on who is asking.",
	"New dice, same table, same stories.",
	"{context} has practiced looking honest in a window.",
	"The log book has an empty line in it.",
	"The measuring board has been wiped. It misses the fish.",
	"A quiet sea today. Good weather for exaggeration.",
	"There is a stool free between the stove and {context}.",
	"Somebody claims to have seen five sixes. In one roll. In the dark.",
	"The dice are dry and the bench is not. Bring a cushion.",
	"{context} says the last game was close. {context} says that every time.",
	"One game takes about as long as mending a small net.",
	"The gulls have left. They heard enough yesterday.",
	"Fresh paint on the boat, old jokes at the table.",
	"{context} has promised not to make anything up. That was the first one.",
	"All the ones have been counted. They are still wild.",
	"The hut smells of tar and coffee, and somebody is shaking a mug.",
	"The big one got away again. We have witnesses, all of them unreliable.",
	"There is a new knot on the wall. Nobody admits to it.",
	"The stove is lit. The stories are already longer.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved game has earned; {} when there is nothing real to say. `unfinished` is a game
## in which mugs have gone up, `finished` how many games have been played.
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
