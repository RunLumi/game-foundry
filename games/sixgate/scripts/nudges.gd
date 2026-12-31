extends RefCounted
## Return nudges (DESIGN.md › Return nudges). The rules (caps, quiet hours, back-off,
## rotation) live in foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
## {context} is the name of a gardener at the table. English only, so other languages get none.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native
## LocalNotifications bridge, and this build does not. The lines below were written by the
## agent that built the game and have NOT been read by a person; AGENTS.md asks for that
## before any of them may be sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const R = preload("res://scripts/rules.gd")

## A game left unfinished on your turn. {context} is the computer player who is furthest ahead.
const OPEN_GATE := [
	"{context} has left the die on the wall for you. It is still your turn.",
	"The courtyard is as you left it. {context} has only swept around the tokens.",
	"Your tokens are standing in the sun. {context} says they look impatient.",
	"Nobody has touched the die. There was some staring at it.",
	"A lap of the courtyard is waiting to be finished.",
	"{context} watered everything except the board. The game is as you left it.",
	"Not one of your tokens has moved. {context} would like that noted.",
	"The gates are as you left them, and so is the game.",
	"{context} is pretending to prune until you come back to the board.",
	"It is your turn in the courtyard. Nobody else may take it.",
	"Somebody keeps walking past the board. It is {context}, and nothing has moved.",
	"The die is where it fell. {context} checked it for fairness anyway.",
	"An unfinished game is still standing in the courtyard.",
	"{context} thinks a six is coming. {context} is often wrong.",
	"The tokens are exactly where you put them.",
	"Your game is out in the courtyard, waiting on you and nobody else.",
	"{context} has counted the squares to home and will not share the result.",
	"Quiet courtyard, unfinished game.",
	"You stopped on your own turn. Your place has been kept.",
	"The others would roll for you, but that is not how it works.",
]
## A game the computer won while you had all but one token home and the last one close.
## {context} is the winner.
const ONE_SHORT := [
	"{context} got home one token ahead of you and has mentioned it since.",
	"You were one token from winning. {context} calls that a comfortable margin.",
	"All but one of your tokens were home. A fresh game is one tap away.",
	"{context} won by a single token and is watering the roses very smugly.",
	"That last game was closer than {context} tells it.",
	"One token short, and the die had other plans.",
	"The gate is open whenever you want the rematch, says {context}.",
	"Your last token was on the final stretch. The path is no longer next time.",
	"{context} admits the last roll could have gone either way. Quietly.",
	"Only your last token was still out. {context} has stopped counting the others.",
	"A rematch takes one roll of the die to begin.",
	"{context} finished first, just.",
	"It came down to the last token. It usually does.",
	"You nearly had it. {context} nearly did not.",
	"The die owes you nothing, but a rematch might be owed.",
	"Somebody left your tokens by the gate, ready for another go.",
	"So close that {context} stopped talking for a whole turn.",
	"Home was in sight for your last token. Care to try it again?",
	"By the gate, {context} is practising looking surprised to win.",
	"Same courtyard, same gardener, fresh die.",
]
## A loss is close when your last token had walked at least this far (of 56).
const CLOSE_FROM := 44

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## The computer side that is furthest along: tokens home first, then steps walked. -1 if none.
static func leader(st: Dictionary, seats: Array) -> int:
	var best := -1
	var best_score := -1
	for s in R.SIDES:
		if st["active"][s] and seats[s] != "person":
			var score := 0
			for p in st["pos"][s]:
				score += maxi(int(p), 0) + (100 if p == R.HOME else 0)
			if score > best_score:
				best_score = score
				best = s
	return best


## Which nudge the saved game has earned: {} when there is nothing real to say. Only games
## with one person at the table earn one, and only once that person has rolled.
static func earned(st: Dictionary, seats: Array, names: Array) -> Dictionary:
	if st.is_empty() or seats.count("person") != 1:
		return {}
	var me: int = seats.find("person")
	if not st["active"][me] or st["counts"][me] == [0, 0, 0, 0, 0, 0]:
		return {}
	if not R.is_over(st):
		var ahead := leader(st, seats)
		return {} if ahead < 0 or st["turn"] != me else {"type": "open_gate", "context": names[ahead], "bank": OPEN_GATE}
	var w := R.winner(st)
	if w != me and R.home_count(st, me) == int(st["n"]) - 1:
		for p in st["pos"][me]:
			if p != R.HOME and p < CLOSE_FROM:
				return {}
		return {"type": "one_short", "context": names[w], "bank": ONE_SHORT}
	return {}


func offer(st: Dictionary, seats: Array, names: Array, day: int) -> Dictionary:
	var e := earned(st, seats, names)
	if e.is_empty():
		return {"scheduled": false, "reason": "not_earned"}
	return scheduler.try_schedule(e["type"], e["context"], e["bank"], day)
