extends RefCounted
## Return nudges (DESIGN.md › Nudges). The rules (caps, quiet hours, back-off, rotation) live in
## foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
## {context} is the name of a regular. English only, so other languages get none.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native
## LocalNotifications bridge, and this build does not. The lines below were written by the
## agent that built the game and have NOT been read by a person; AGENTS.md asks for that
## before any of them may be sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")

const OPEN_ROUND := [
	"{context} is guarding your striker with a teacup. The teacup is winning.",
	"The queen is still on the board. She has started to look at the clock without numbers.",
	"Your last line is in the powder. Nobody has dusted it.",
	"Homi blew on the board once. He was asked not to do it again.",
	"One of your pieces lies a finger from the corner. It has lain there all afternoon.",
	"{context} says the board is not crooked. {context} checked twice, with a biscuit.",
	"The fern leaned over to see your position. It has no advice.",
	"Tara polished her glasses and looked at your next stroke. She said nothing, slowly.",
	"Somebody moved the sugar. Nobody moved your pieces.",
	"The lamp is on over the board. It makes the queen look innocent.",
	"Your turn is exactly where you put it down.",
	"{context} has ordered a second tea on the strength of your hesitation.",
	"A black piece is pretending to be in the way. You may know better.",
	"The powder has settled. So has Homi.",
	"Nilu counted the pieces. There are as many as before.",
	"The bell on the counter rang by itself. It was not about the game.",
	"Two rails and a corner would do it. That is all the clock will say.",
	"{context} would take the shot from the left. {context} misses from the left.",
	"The biscuit jar is half empty and the board is half full.",
	"The chair opposite yours is still warm. {context} only went for milk.",
]
const NEXT_ROUND := [
	"Fresh powder on the board. Nobody has drawn a line in it yet.",
	"Nilu won a board against the fern. She is not proud of it.",
	"{context} has been practising the long shot. The tea urn has a new dent.",
	"The queen is back in the middle, as if nothing had happened.",
	"Homi has a theory about the left corner. It is the same as last week.",
	"The striker was found in the biscuit jar. It has been wiped.",
	"Nineteen pieces, one circle, and nobody has broken it.",
	"Tara says the board runs a little fast today. It runs as it always does.",
	"{context} offered to begin. You may want to do something about that.",
	"Somebody put the cream pieces on the saucers. They are back now.",
	"The window light has reached the far rail. It is a good time for the far rail.",
	"Nilu bets one biscuit on herself. It is a small biscuit.",
	"The ceiling lamp was dusted. The board was not, on purpose.",
	"{context} has a clean shirt on and expects to be noticed.",
	"Homi sat down in your chair and got up again. It is not his height.",
	"The fern has been turned round, so that it stops taking sides.",
	"There is tea, there is powder, and there is one person too few.",
	"Tara missed yesterday. She has described it as an experiment.",
	"The corner pockets are empty. They would like it otherwise.",
	"{context} has learned to whistle while aiming. Come and put a stop to it.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved game has earned; {} when there is nothing real to say. `unfinished` is a board
## that is being played, `finished` how many boards are over.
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
