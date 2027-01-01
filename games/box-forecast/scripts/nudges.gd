extends RefCounted
## Return nudges (DESIGN.md › Nudges). The rules (caps, quiet hours, back-off, rotation) live in
## foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
## {context} is how many plates still stand. English only, so other languages get none.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native
## LocalNotifications bridge, and this build does not. The lines below were written by the
## agent that built the game and have NOT been read by a person; AGENTS.md asks for that
## before any of them may be sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")

const OPEN_ROUND := [
	"{context} plates are still standing. They have started to lean on each other.",
	"The dice are where you left them. {context} plates are pretending not to look.",
	"{context} plates up, and the sky in the lid has not made up its mind.",
	"The boat is still out. So are {context} plates.",
	"Somebody dusted the box. {context} plates stayed up on purpose.",
	"{context} plates standing. The harbour master says nothing, loudly.",
	"The next roll has been the same since you opened the box. It is patient.",
	"{context} plates are up past their bedtime.",
	"The harbour master finished this box with the same dice. He is not telling.",
	"The tide went out, came back, and found {context} plates standing.",
	"{context} plates. One of them is the 1. It usually is.",
	"The lid is open and it may rain in there. {context} plates to go.",
	"Two dice, {context} plates, and a boat that would like to go home.",
	"The dial still points at the same weather. {context} plates could change that.",
	"{context} plates are holding a small meeting. You are on the agenda.",
	"A gull looked into the box and counted {context}. Gulls are not reliable.",
	"Your box is open at the same page. {context} plates, all in good time.",
	"{context} plates up. The 7 thinks it is the favourite. It has a point.",
	"The sea in the lid has been going up and down. The {context} plates have not.",
	"The box is not shut, strictly speaking. {context} plates, strictly standing.",
]
const NEXT_ROUND := [
	"The plates are all up again. They do that when nobody is watching.",
	"A 7 comes up more than anything else. Do with that what you like.",
	"The harbour master has polished the dice. It makes no difference, and he knows it.",
	"Forecast for a fresh box: 11. Forecast for tea: now.",
	"The sky in the lid is clearing. It is paint, but still.",
	"Somewhere a 12 is waiting to ruin a perfectly good box.",
	"The little boat went out without you. It is going in circles.",
	"Nobody ever regrets putting down the 9 first. Ask the 9.",
	"The box shuts about once in ten, if you choose well. Somebody has to be the once.",
	"The dice were fair again this morning. He checked.",
	"There is room on the quay for one more box.",
	"The 1 would like it known that it is useful. Briefly, and at the end.",
	"Wind from the west, two dice, light cloud over the 8.",
	"The red paint is dry. You may touch the box.",
	"A box with known rolls is like a weather report for yesterday, only harder.",
	"The harbour master left 9 last night and slept well. Anybody can leave 9.",
	"Three ones in a row are possible. They are also rude.",
	"The flags are folded and ready. They come out when the box is shut.",
	"The gull is back. It wants to know what 4 + 5 is.",
	"Fog at sea, clear in the box.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved game has earned; {} when there is nothing real to say. `unfinished` is a box with
## plates down that is not over, `finished` how many boxes have ended.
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
