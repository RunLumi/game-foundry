extends RefCounted
## Return nudges (DESIGN.md › Nudges). The rules (caps, quiet hours, back-off, rotation) live in
## foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
## {context} is the title of the open picture. English only, so other languages get none.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native
## LocalNotifications bridge, and this build does not. The lines below were written by the
## agent that built the game and have NOT been read by a person; AGENTS.md asks for that
## before any of them may be sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")

const OPEN_PICTURE := [
	"{context} is still on the table. Nobody has sneezed.",
	"We dusted round your pieces. All of them are where you left them.",
	"There is a hole in {context} shaped like something you know.",
	"The drawer sticks a little. The pieces in it do not mind.",
	"A piece of sky turned out to be a piece of sleeve.",
	"{context} has kept its gaps open for you.",
	"Somebody sat down by your picture and set nothing. We watched.",
	"The rim is holding. It asked how long the middle will be.",
	"One of the dark pieces is not as dark as it pretends.",
	"The tray for {context} is exactly as heavy as yesterday.",
	"Your last piece went in with a good sound. There are more.",
	"The cat walked round your picture, not over it. This is rare.",
	"Half of {context} is there. The other half is in five drawers.",
	"There is a figure left that looks like nothing at all from behind.",
	"The glue pot stays shut. This one is meant to come apart again.",
	"We held a loose piece to the light. It is still loose.",
	"A corner of {context} would like company.",
	"The lamp over your picture is a good one. It is on.",
	"Two pieces in the light drawer have been lying next to their neighbors.",
	"No one has looked under the lid. We promise.",
]
const NEXT_PICTURE := [
	"{context} is done and back in its box. The next box is right behind it.",
	"The saw is sharp and there is a new picture on the bench.",
	"Sawdust on the floor again. That usually means a new cut.",
	"{context} is finished. Its cat has gone back to sleep.",
	"There is a box on the shelf with a snail in it somewhere.",
	"The same picture, sawn another way, is a different evening.",
	"You have a star on {context}. There is room for two more.",
	"A teapot-shaped piece is looking for a teapot-shaped hole.",
	"The shelf creaks a little on the left. That is where the new ones are.",
	"We tried sawing a giraffe. It did not fit the box.",
	"{context} came apart neatly. The next one is waiting its turn.",
	"Rain on the workshop roof. Good light over the table.",
	"There is a picture on the shelf where a dog knows something.",
	"The next lid has a lot of blue in it. You have been warned.",
	"Somebody asked for a puzzle without edges. We gave them soup.",
	"The bird piece turns up in more boxes than it admits.",
	"A quiet box, a big one, and a cup next to it.",
	"One of the pictures has a fish where nobody expects a fish. You will see.",
	"The bench is clear since {context}. It looks odd that way.",
	"The key-shaped piece opens nothing. It fits beautifully.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved game has earned; {} when there is nothing real to say. `unfinished` is a picture
## with some pieces set, `finished` how many have been completed.
static func earned(unfinished: bool, title: String, finished: int) -> Dictionary:
	if unfinished:
		return {"type": "open_picture", "context": title, "bank": OPEN_PICTURE}
	if finished > 0:
		return {"type": "next_picture", "context": title, "bank": NEXT_PICTURE}
	return {}


func offer(unfinished: bool, title: String, finished: int, day: int) -> Dictionary:
	var e := earned(unfinished, title, finished)
	if e.is_empty():
		return {"scheduled": false, "reason": "not_earned"}
	return scheduler.try_schedule(e["type"], e["context"], e["bank"], day)
