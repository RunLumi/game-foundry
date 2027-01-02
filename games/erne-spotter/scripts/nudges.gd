extends RefCounted
## Return nudges (DESIGN.md › Return nudges). The rules (caps, quiet hours, back-off, rotation) live
## in foundry/nudge_scheduler.gd; this file owns the one trigger and its lines. The trigger is real
## state: a word that has come due again. The line carries that word's own clue and letter count,
## never the answer, so the notification is a small puzzle by itself.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native
## LocalNotifications bridge, and this build does not. The lines were written by the agent that
## built the game and have NOT been read by a person; AGENTS.md asks for that before any is sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const Spotter = preload("res://scripts/spotter.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")

const DUE := [
	"Still on your list: {context}.",
	"{context} got away last time. It is still perched there.",
	"A clue is waiting for you: {context}.",
	"You have met this one before: {context}.",
	"{context}. The first letter may be all you need.",
	"The notebook has an empty line beside {context}.",
	"Some crossword is about to ask you for {context}.",
	"{context}. Say it over your coffee, then check.",
	"One to look at again: {context}.",
	"{context}. It was on the tip of your pencil.",
	"The erne kept this one for you: {context}.",
	"No rush. {context} is not going anywhere.",
	"{context}. A short word worth keeping.",
	"A quiet one to think over: {context}.",
	"{context}. Have it ready before you open the book.",
	"Last seen in a corner of your own: {context}.",
	"{context}. Some days it comes straight away.",
	"A small gap in the notes: {context}.",
	"Try this one while the kettle boils: {context}.",
	"{context}. Met once, not yet kept.",
	"The page is still open at {context}.",
	"{context}. Worth a second look.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications")


## The due word's clue with its letter count, or {} when nothing is due.
static func earned(data: Dictionary) -> Dictionary:
	var due := Spotter.due_words(data["records"], int(data["corner"]) + 1)
	if due.is_empty():
		return {}
	var word: String = due[0]
	return {"type": "due_word", "context": "%s (%d)" % [Words.clue(word), word.length()], "bank": DUE}


## The lines of a bank in the player's language.
static func spoken(bank: Array) -> Array:
	return bank.map(func(l: String) -> String: return I18n.t(l))


func offer(data: Dictionary, day: int) -> Dictionary:
	var e := earned(data)
	if e.is_empty():
		return {"scheduled": false, "reason": "not_earned"}
	return scheduler.try_schedule(e["type"], e["context"], spoken(e["bank"]), day)
