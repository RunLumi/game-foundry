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
	"Your camel coat is still on the board where you left it. {context} has not touched it.",
	"A charcoal coat can wait. Your move, whenever the tea is ready.",
	"The chalk lines are still on the flannel. Follow the stitches from where you stopped.",
	"Three pieces in your pocket are waiting for a square. {context} is watching them.",
	"One of your pawns can see a long way up the board. Look at it again.",
	"The lining of that turned piece is still showing. It may want to go somewhere.",
	"{context} has left the board as it was. Nobody has moved a coat since you stopped.",
	"The flannel is warm where you were sitting. The position is not going anywhere.",
	"Your rook has an open file. {context} has noticed it too.",
	"The game is saved coat by coat. Take your time over the next move.",
	"{context} has put a charcoal piece where you could take it. Think about it.",
	"The small table is quiet tonight. One move and the position changes.",
	"Every piece on the board is where you put it. The move is still yours.",
	"A knight can jump over anything. Yours is waiting to be asked.",
	"The pocket holds what you took, unturned. It is worth a second look.",
	"{context} would like to know what you were planning with that gold.",
	"A position with two good moves is the best kind to find yourself in. Yours is half done.",
	"No check has been chalked on the board yet. Perhaps you will give one.",
	"Sit down with the board. The stitches on each coat will tell you the rest.",
	"The pieces are laid out on the cloth and nothing has been decided yet.",
]
const CLOSE_GAME := [
	"That one was level on material. {context} will want the rematch.",
	"A draw by repetition is a fair result when neither side would give way.",
	"The count came out a pawn apart. Close enough to look at again.",
	"{context} kept the last lining turned up until the end. Worth remembering.",
	"The game ended with the pieces even. The next one starts on a clean board.",
	"Close games teach the most. This one has a move or two to reconsider.",
	"A few points of material decided it. Lay the pieces out again and see.",
	"{context} took the last pawn and then stopped. The board is clear for another go.",
	"You were a rook short of a win. The same board can still give you the rook.",
	"The pockets were nearly even at the end. Close games are won in the pockets.",
	"That was level to the last move. Shall we see whether the coats hold?",
	"A draw is a draw. The chalk is still on the board if you want to study it.",
	"{context} would call it a fair game. So would the pawns.",
	"Narrow games are the ones to come back to. Start again when the cloth is smooth.",
	"Neither side could give way, so the board was shared. Good flannel for it.",
	"The material was level and the repetition was honest. Another game is ready.",
	"{context} says the knight was the difference. Look at the squares it could reach.",
	"The game went long and stayed even. A new board is laid out whenever you are.",
	"Close games turn on one stitch. Look for the one that mattered.",
	"A narrow result is still a result. The next game starts from the same table.",
]
## A game is close when the material is within this many pawns' worth.
const CLOSE_POINTS := 3.0

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved game has earned: {} when there is nothing real to say. `counted` says the
## game ended; `margin` is the material difference at its end, a pawn counting 1; `won` whether you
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
