extends RefCounted
## Return nudges (DESIGN.md › Nudges). The rules (caps, quiet hours, back-off, rotation) live in
## foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
## {context} is the garden, for example Orchard 12. English only, so other languages get none.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native
## LocalNotifications bridge, and this build does not. The lines below were written by the
## agent that built the game and have NOT been read by a person; AGENTS.md asks for that
## before any of them may be sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")

const OPEN_ROUND := [
	"A pumpkin in {context} is exactly where you left it. It has no legs.",
	"The badger in {context} is leaning on a pumpkin and calls it a break.",
	"{context}: one hole is still open. The draught has been mentioned.",
	"In {context} somebody has sat down beside a pumpkin. He has stripes.",
	"The pumpkin in {context} thinks it is staying outside. Opinions differ.",
	"{context} is half tidy, which is the untidiest kind.",
	"There are paw prints in {context}, and they all stop at the same place.",
	"The badger has walked round the pumpkin in {context} twice, just to be sure.",
	"A leaf has landed on a pumpkin in {context}. That is all the news.",
	"{context} is waiting. The badger is not good at waiting, but he is good at standing.",
	"In {context} the lantern is lit and nobody is under it.",
	"One more push in {context}. The badger says two.",
	"The pumpkins in {context} have been counted again. Still not all of them inside.",
	"Somebody has written PULL on a pumpkin in {context}. The badger finds that unkind.",
	"{context} looks the same from the other side. The badger has checked.",
	"The scarf is back on. {context} can go on when you are.",
	"A hedge in {context} has been looked at very hard. It did not move.",
	"The badger in {context} has had his tea and a new idea. Mostly tea.",
	"In {context} a pumpkin is one square from being useful.",
	"The cellar door in {context} is open. Mice have sent a question.",
]
const NEXT_ROUND := [
	"New pumpkins outside. Nobody saw who put them there.",
	"The badger has swept the cellar. It took him one minute and a speech.",
	"There is frost on the hedge this morning, and one garden not done yet.",
	"The pumpkins in the cellar are glowing quietly. There is room for more.",
	"A garden has turned up behind the barn. It was always there.",
	"The badger has been pushing the door that says pull.",
	"Somebody grew pumpkins in the yard, between the stones, out of spite.",
	"The barrels have been moved. The way round is different now.",
	"The badger would like to push something. Anything.",
	"Three pumpkins, three holes, and no obvious reason why it should be hard.",
	"The hay is in. The pumpkins are not.",
	"There is a pumpkin in the orchard that is too round to stay where it is.",
	"The scarf has been washed. It is a little shorter, and so is his temper.",
	"The next garden is small. The badger says that is how they get you.",
	"All quiet on the farm, apart from one pumpkin that disagrees.",
	"The badger has drawn a plan in the sand, and then walked through it.",
	"Someone has stacked the flowerpots exactly where one would like to walk.",
	"The cellar smells of apples and a job nearly finished.",
	"The moon is out. So are the pumpkins.",
	"The badger is up early. That is, he has not been to bed.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved game has earned; {} when there is nothing real to say. `unfinished` is a garden
## in which a pumpkin was rolled, `finished` how many gardens are done.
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
