extends RefCounted
## Return nudges (DESIGN.md › Nudges). The rules (caps, quiet hours, back-off, rotation) live in
## foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
## {context} is the house, for example Mill Street 7. English only, so other languages get none.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native
## LocalNotifications bridge, and this build does not. The lines below were written by the
## agent that built the game and have NOT been read by a person; AGENTS.md asks for that
## before any of them may be sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")

const OPEN_ROUND := [
	"{context} still has a light on. Somebody is reading.",
	"The upstairs window at {context} went dark, and the one beside it came on.",
	"{context}: three windows lit. That is what the neighbours counted too.",
	"Nobody at {context} can find the right switch. To be fair, it is not where you would put it.",
	"The milkman is due at {context} in a few hours. The lights are still on.",
	"At {context} the hall light is arguing with the landing light again.",
	"{context} is the bright one tonight. The cat across the road has noticed.",
	"A flower pot at {context} is waiting to hear whether it was the right window.",
	"The wiring at {context} dates from a year when that seemed a good idea.",
	"Someone at {context} said goodnight an hour ago. The lamp did not hear.",
	"{context} has its shutters half done, like a sentence with no end.",
	"One press at {context} made it worse. That is allowed.",
	"The street lamp outside {context} feels it is doing all the work.",
	"At {context}, the kitchen light is on for nobody in particular.",
	"{context} would like to sleep. It says so with every window.",
	"The moon is waiting behind the roof of {context}. It can wait.",
	"Two windows at {context} keep swapping. You left them to it.",
	"The last bus has gone past {context}. The lights saw it off.",
	"{context} is as you left it. Houses are good at that.",
	"A moth has settled at {context}. It thinks the light is for it.",
]
const NEXT_ROUND := [
	"The next house on the row has left every light on. Typical.",
	"A new front door, the same old wiring.",
	"Somebody down the row is still up. You can tell from here.",
	"The house next door has a tower. The tower has opinions about switches.",
	"One more house and the whole terrace is dark on this side.",
	"The row is quiet except for one address.",
	"The next house has a blind wall where a window used to be. It changes things.",
	"A lamp came on down the street just as the last one went out.",
	"The neighbours have seen how you did the last house. They have left theirs on.",
	"There is a house ahead whose lights could be out in five presses. It says so itself.",
	"The street sign is the only thing awake on this stretch. Nearly.",
	"The next house is narrow and tall, and lit from top to bottom.",
	"Down the row a door is shut and everything above it is glowing.",
	"The baker starts at four. Before that, a few more shutters.",
	"The row gets longer at night. There is another house.",
	"Next door they sleep with the landing light on. Not tonight.",
	"A fresh front: nobody has pressed a thing, and no flower pot is out.",
	"The moon did one house and would like to do another.",
	"The next house looks easy from the pavement. They all do.",
	"There is a house down the row that nobody has said goodnight to.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved game has earned; {} when there is nothing real to say. `unfinished` is a house
## with a press in it, `finished` how many houses are asleep.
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
