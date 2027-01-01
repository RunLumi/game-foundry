extends RefCounted
## Return nudges (DESIGN.md › Nudges). The rules (caps, quiet hours, back-off, rotation) live in
## foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
## {context} is the name of the stop the journey has reached. English only, so other languages get none.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native
## LocalNotifications bridge, and this build does not. The lines below were written by the
## agent that built the game and have NOT been read by a person; AGENTS.md asks for that
## before any of them may be sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")

const OPEN_ROUND := [
	"The train is standing at {context}. So is your hand.",
	"Ted has been looking at his cards as if they might change.",
	"A trick is half played. The cards are face up and slightly embarrassed.",
	"Winnie has poured the tea and is pretending not to wait.",
	"Arthur says he would have led trumps. Arthur always says that.",
	"{context}, and nobody has got off. There are cards on the rug.",
	"Your king is still in your hand, wondering whether you noticed.",
	"The ticket inspector came by. All four of you said you were going solo.",
	"Somebody said misère. It has gone very quiet.",
	"There are trumps about. That is all we may say.",
	"The window has been admired. It is your card.",
	"Ted hummed something. Winnie thinks it was information.",
	"Two of the spades have been seen near {context}. The rest are at large.",
	"The rug has slipped a little. The cards have not.",
	"Arthur has put his hand face down and is holding it with his thumb.",
	"A sheep looked in at {context}. It would have followed suit.",
	"Nobody has touched your cards. Ted was asked twice.",
	"The thermos is empty and the trick is not.",
	"Winnie knows who has the ace. She is not saying, and it is not you.",
	"The signal is green. The card is yours.",
]
const NEXT_ROUND := [
	"Four seats by the window, and one of them is yours.",
	"Next stop {context}. Somebody will propose before then.",
	"Arthur has brought a new pencil for the score.",
	"Ted has promised to be sensible. He said that at {context} too.",
	"The pack has been shuffled. Nobody looked, apart from Ted.",
	"Winnie dreamed of thirteen low cards. She woke up happy.",
	"The rug is over the knees and the cards are on the rug.",
	"Eight hands, which is about one pot of tea.",
	"A prop is waiting for a cop. It happens to the best of them.",
	"The last journey is settled. Arthur has checked it three times.",
	"It looks like rain over {context}. Good weather for a solo.",
	"Somebody left a queen on the luggage rack. We have put her back.",
	"Winnie has a system. It involves passing.",
	"The compartment is warm, and Ted has stopped singing.",
	"There is an abundance going, if anybody has the cards.",
	"The guard plays too. He only ever says pass.",
	"Window seat, clean cards, and a thermos.",
	"{context} has a new sign and the same old cat.",
	"Arthur counts trumps on his fingers. He needs both hands now.",
	"The train is on time, which surprised everybody.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved game has earned; {} when there is nothing real to say. `unfinished` is a hand
## that is being played, `finished` how many journeys are over.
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
