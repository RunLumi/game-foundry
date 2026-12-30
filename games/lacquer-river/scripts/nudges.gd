extends RefCounted
## Return nudges (DESIGN.md › Nudges). The rules (caps, quiet hours, back-off, rotation) live in
## foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
## {context} is the opponent's name. English only, so other languages get none.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native
## LocalNotifications bridge, and this build does not. The lines below were written by the
## agent that built the game and have NOT been read by a person; AGENTS.md asks for that
## before any of them may be sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")

const OPEN_BOARD := [
	"Your red pieces are where you left them. {context} has not touched one.",
	"The river is quiet. Your move, whenever the kettle has boiled.",
	"{context} moved last and has been looking at the ceiling since.",
	"One of your soldiers is a step from the river. It is a long step.",
	"Your horse is still on the board, and so is whatever was standing on its leg.",
	"Your cannon would like something to jump over. Have a look.",
	"The game is saved move by move. Take your time over the next one.",
	"{context} thinks your left side is empty. Is it?",
	"Your general has not left the palace. Sensible. The rest is up to you.",
	"Nobody has been thrown in the river since you stopped.",
	"An unfinished game keeps well. Yours is still open at the same move.",
	"The elephants are on their own bank, as elephants are. Your move.",
	"{context} has nothing planned this evening. The board is set where you left it.",
	"Your rook is looking down a line. You may see what it sees.",
	"A position with two good moves is a nice thing to come back to. Yours may have three.",
	"It was your turn when you put this down, and it still is.",
	"The palace doors are shut and the river is flat. One move changes both.",
	"Your fan-bearing advisor has nothing to add. The next move is yours.",
	"{context} left a piece near the river. Perhaps on purpose.",
	"The gold board is out, the pieces are standing, and it is your move.",
]
const CLOSE_GAME := [
	"That one could have gone the other way. {context} knows it too.",
	"You and {context} threw nearly the same number of pieces in the river.",
	"A narrow one. The board is clear if you want another.",
	"{context} won by about a soldier. Soldiers can be found.",
	"Close games are the good ones. There is another in the box.",
	"The last game hung on a move or two. You may remember which.",
	"{context} is still a little surprised to have won that.",
	"It was level until late. Red moves first, if you care to.",
	"A draw is two people being careful. Somebody could be less careful.",
	"Nearly the same pieces left on both banks. Shall we count again?",
	"{context} would play that ending again. Would you?",
	"The river took its share from both sides. A new game starts dry.",
	"One tempo short is not far. The pieces are back in place.",
	"That game went long and stayed close. The next may be quicker.",
	"{context} kept one piece more than you. One.",
	"Your cannon ran out of things to jump over. In a new game there are plenty.",
	"You were a move away. It happens on the river.",
	"Same board, same ferryman, new game.",
	"The horses were level, the rooks were level, the result was not. Try again?",
	"A close game is a good reason for a second one.",
]
## A game is close when the material is within this many soldiers' worth.
const CLOSE_POINTS := 3.0

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved game has earned: {} when there is nothing real to say. `counted` says the
## game ended; `margin` is the material difference at its end, a soldier counting 1; `won` whether you
## won it. A game that ended level is a close game.
static func earned(st: Dictionary, two: bool, opponent: String, counted: bool, margin: float, won: bool) -> Dictionary:
	if two or st.is_empty() or (st["log"] as Array).is_empty():
		return {}
	if not counted:
		return {"type": "open_board", "context": opponent, "bank": OPEN_BOARD}
	if margin <= CLOSE_POINTS and not won:
		return {"type": "close_game", "context": opponent, "bank": CLOSE_GAME}
	return {}


func offer(st: Dictionary, two: bool, opponent: String, day: int, counted: bool = false, margin: float = 0.0, won: bool = false) -> Dictionary:
	var e := earned(st, two, opponent, counted, margin, won)
	if e.is_empty():
		return {"scheduled": false, "reason": "not_earned"}
	return scheduler.try_schedule(e["type"], e["context"], e["bank"], day)
