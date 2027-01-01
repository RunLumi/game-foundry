extends RefCounted
## Return nudges (DESIGN.md › Nudges). The rules (caps, quiet hours, back-off, rotation) live in
## foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
## {context} is the name of a neighbour. English only, so other languages get none.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native
## LocalNotifications bridge, and this build does not. The lines below were written by the
## agent that built the game and have NOT been read by a person; AGENTS.md asks for that
## before any of them may be sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")

const OPEN_ROUND := [
	"{context} has been holding a pair of aces and a cup of tea. One of them is getting cold.",
	"The house is three storeys high and waiting for a fourth.",
	"Your cards are still on the roof. A pigeon has looked at them and moved on.",
	"{context} says it is your turn. {context} has said so to the kumquat as well.",
	"Nobody has passed. Nobody has played. The washing is nearly dry.",
	"There is a two about. That is all the roof will say.",
	"Bo offered to play your cards for you. He was told to sit down.",
	"The shutter is half down. That usually means somebody is thinking.",
	"Mei has sorted her hand four times. It is the same hand.",
	"Your straight is missing one card, or it is not. We have not looked.",
	"{context} is humming. It may be nerves.",
	"The stool by the water tank is still yours.",
	"Rosa has one eye on the soup and one on the discard pile.",
	"A breeze took the flag and brought it back.",
	"The lowest card has gone. The rest is up to you.",
	"Somebody downstairs asked what the noise was. It was Bo, passing.",
	"{context} would like it known that waiting is also a strategy.",
	"Thirteen cards were dealt. Some of them are still yours to worry about.",
	"The antenna gets two channels and a good view of your hand. It tells nobody.",
	"The lamp is on and the deck is where you left it.",
]
const NEXT_ROUND := [
	"The deck has been shuffled by {context}, who takes it personally.",
	"Four stools, three people. The roof looks lopsided.",
	"Bo has a theory about threes. Nobody has asked to hear it.",
	"The kumquat has a new fruit. Otherwise all is as you left it.",
	"Mei won against herself this morning and is not proud of it.",
	"It is a fine evening for getting rid of things. Cards, mostly.",
	"{context} has been practising full houses on the kitchen table.",
	"Rosa says the last deal was fair. She says it a little too often.",
	"The washing is in, so there is room to play.",
	"Somebody chalked the score on the water tank. The rain disagreed.",
	"{context} would like your cards this time. You may have theirs.",
	"A pair of sevens was found under the stool. They have been returned.",
	"The view is free and so is the seat by the antenna.",
	"Bo passed the salt yesterday and everyone waited for the next round.",
	"Mei counts the twos. Rosa counts Mei. It works out.",
	"The roof has been swept, apart from the corner with the pigeon.",
	"{context} bet a kumquat on winning. The tree has been informed.",
	"The neon across the street is fixed, so you can see your hand at night.",
	"A new deal is free. The advice from {context} is free as well.",
	"Tea is on, cards are out, and nobody has kept score since Tuesday.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved game has earned; {} when there is nothing real to say. `unfinished` is a hand
## that is being played, `finished` how many hands are over.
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
