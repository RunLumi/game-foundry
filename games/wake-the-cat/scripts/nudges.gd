extends RefCounted
## Return nudges (DESIGN.md › Nudges). The rules (caps, quiet hours, back-off, rotation) live in
## foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
## {context} is the room, for example Sunroom 12. English only, so other languages get none.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native
## LocalNotifications bridge, and this build does not. The lines below were written by the
## agent that built the game and have NOT been read by a person; AGENTS.md asks for that
## before any of them may be sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")

const OPEN_ROUND := [
	"The light in {context} is still going past the cat.",
	"{context}: one mirror is standing there and does not know why.",
	"The cat in {context} has turned over once. That was all.",
	"There is a stripe of sun on the floor in {context}. The cat has noticed. The cat has not moved.",
	"{context} is as you left it, only the dust has settled.",
	"A mirror in {context} is showing the ceiling to nobody.",
	"The cat dreams in {context}. One ear is listening.",
	"In {context} the sun is trying the armchair again.",
	"Somebody left the light on in {context}. It was the sun.",
	"The cat in {context} is warm on one side only.",
	"{context} is waiting for a mirror and has all morning.",
	"The light in {context} has found the wall. It likes the wall.",
	"A tail moved in {context}. We are fairly sure.",
	"In {context} it is still five minutes before breakfast.",
	"The mirrors in {context} have been dusted. They are ready when you are.",
	"One square in {context} is brighter than it needs to be.",
	"The cat in {context} would like it noted that it is not asleep. It is resting.",
	"{context} still smells of toast and unfinished business.",
	"The sun came by {context} and left a note on the floor.",
	"Nothing has fallen off a shelf in {context} yet. The cat is asleep, after all.",
]
const NEXT_ROUND := [
	"A new room, the same cat, a different spot. It moves at night.",
	"The cat was awake at four. Now it needs your help to be awake at nine.",
	"There is a mirror by the door that has not been used today.",
	"The flowers have turned toward the window. They are being optimistic.",
	"Breakfast is ready. Only the sun is missing.",
	"The cat has found a new place to sleep. It is not a sensible place.",
	"Somebody has moved the armchair. The light will have to go round it.",
	"The baby slept through. Everybody walks on tiptoe.",
	"The attic has two windows and a cat that ignores both.",
	"The curtains are open. The rest is up to you.",
	"A clear morning, and one cat too few in it.",
	"The cat has been told about the sun. It wants to see it first.",
	"There is a warm spot in this house. The cat is two squares away from it.",
	"The mirrors are back in the drawer, all facing the same way.",
	"The kettle is on. The cat is off.",
	"Last seen: one cat, under a table, with its eyes shut.",
	"Fresh light today, straight from the window.",
	"The porch glass has been washed. Now it does both things again.",
	"The sun is up. One of the two of them has to be.",
	"A paw was seen in the hallway. It was not doing anything.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved game has earned; {} when there is nothing real to say. `unfinished` is a room
## with a mirror in it, `finished` how many rooms are done.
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
