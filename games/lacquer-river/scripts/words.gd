extends RefCounted
## Every sentence the play screen says, as complete English sentences for I18n.t. The sentence line
## picks one by priority: refusal, game over, check, note, hint, the selected piece, then the
## crossing's goal or whose move it is. Host is main.gd.

const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")
const Problems = preload("res://scripts/problems.gd")

## The chapter names, in order; shown in the header as "First crossings 1".
const TITLES := ["First crossings", "Over the screen", "The horse's leg", "Face to face", "Two moves", "Three moves"]


## The chapter's promise, one sentence per chapter.
static func goal(chapter: int) -> String:
	match chapter:
		0: return I18n.t("Checkmate in one move with a rook.")
		1: return I18n.t("Checkmate in one move. The cannon needs a piece to jump over.")
		2: return I18n.t("Checkmate in one move with a horse.")
		3: return I18n.t("Checkmate in one move. Your own general helps from afar.")
		4: return I18n.t("Checkmate by your second move.")
	return I18n.t("Checkmate by your third move.")


## What the sentence line says now, given the host's marks and state.
static func sentence(h) -> String:
	if h.warn != "":
		return h.warn
	if h.in_position():
		return h.note if h.note != "" else _crossing_sentence(h)
	if h.over():
		return over_line(h)
	# Check comes before what was just taken: it is what the player has to answer.
	if h.sel < 0 and h.hint_why == "" and not h.computers_turn() and not h.checkers.is_empty():
		return check_line(h)
	if h.note != "":
		return h.note
	if h.hint_why != "":
		return h.hint_why
	if h.sel >= 0:
		return move_line(R.type_of(int(h.st["board"][h.sel])))
	return turn_line(h)


## Two ways to be in check need their own words: the generals face each other, or a piece attacks.
static func check_line(h) -> String:
	if h.checkers.size() == 1 and R.type_of(int(h.st["board"][h.checkers[0]])) == R.GENERAL:
		return I18n.t("The generals face each other. Step aside or put a piece between.")
	return I18n.t("Check. Move the general, block the line or take the piece.")


static func _crossing_sentence(h) -> String:
	if h.position_solved:
		return I18n.t("Checkmate. Each cross shows a point he cannot reach.")
	if h.pos_play.state() == "failed":
		return I18n.t("This line is over. Undo takes it back.")
	if h.sel >= 0:
		return move_line(R.type_of(int(h.st["board"][h.sel])))
	if h.hint_why != "":
		return h.hint_why
	if h.pos_index == 0:
		return I18n.t("Slide the rook to the top edge.")
	return goal(Problems.chapter_of(h.pos_index))


## What a screen reader hears when the line changes: also the other side's last move, which the
## screen only draws.
static func spoken(h) -> String:
	var log: Array = h.st["log"]
	var line: String = h.sentence.text
	if log.is_empty() or h.warn != "" or h.sel >= 0 or h.computers_turn() or h.board == null:
		return line
	var to := R.to_of(int(log[-1]))
	if R.side_of(int(h.st["board"][to])) == h.my_side() and not h.data["two"]:
		return line
	return h.board.spoken(to) + ". " + line


static func turn_line(h) -> String:
	if h.computers_turn():
		return I18n.t("%s is thinking.") % h.opponent()
	if h.data["two"]:
		return I18n.t("%s to move.") % h.side_name(int(h.st["turn"]))
	return I18n.t("Your move.")


## The result sheet's heading: who won, or a draw.
static func result_title(h) -> String:
	var w: int = int(h.st["winner"])
	if w < 0:
		return I18n.t("Draw")
	if h.data["two"]:
		return I18n.t("%s won") % h.side_name(w)
	return I18n.t("You won") if w == h.me else I18n.t("%s won") % h.opponent()


## The result sheet's line: how the game ended.
static func reason(h) -> String:
	match str(h.st["over"]):
		"mate":
			return I18n.t("Checkmate. The general cannot escape.")
		"stuck":
			return I18n.t("The side to move has no legal move.")
		"perpetual":
			return I18n.t("One side gave check with every move, and that loses.")
		"repeat":
			return I18n.t("The same position came up for the third time.")
		"quiet":
			return I18n.t("60 moves by each side without taking a piece.")
	return I18n.t("The game reached 400 moves.")


## Game over: who won, and why.
static func over_line(h) -> String:
	var mine: bool = int(h.st["winner"]) == h.my_side() and not h.data["two"]
	match str(h.st["over"]):
		"mate":
			return I18n.t("Checkmate. You win.") if mine else I18n.t("Checkmate. %s wins.") % _victor(h)
		"stuck":
			return I18n.t("No legal move. You win.") if mine else I18n.t("No legal move. %s wins.") % _victor(h)
		"perpetual":
			return I18n.t("Perpetual check. You win.") if mine else I18n.t("Perpetual check. %s wins.") % _victor(h)
		"repeat":
			return I18n.t("Draw by repetition.")
		"quiet":
			return I18n.t("Draw. No piece was taken for a long time.")
	return I18n.t("Draw. The game reached 400 moves.")


static func _victor(h) -> String:
	return h.side_name(int(h.st["winner"])) if h.data["two"] else h.opponent()


static func kind(t: int) -> String:
	match t:
		2: return I18n.t("Advisor")
		3: return I18n.t("Elephant")
		4: return I18n.t("Horse")
		5: return I18n.t("Rook")
		6: return I18n.t("Cannon")
		7: return I18n.t("Soldier")
	return I18n.t("General")


## How a piece moves, one sentence, for the selected piece.
static func move_line(t: int) -> String:
	match t:
		2: return I18n.t("Advisor: one step diagonally, inside the palace.")
		3: return I18n.t("Elephant: two steps diagonally, on its own bank.")
		4: return I18n.t("Horse: one step straight, then one diagonally outward.")
		5: return I18n.t("Rook: any distance straight.")
		6: return I18n.t("Cannon: moves straight. It takes by jumping over one piece.")
		7: return I18n.t("Soldier: one step forward. Past the river, also sideways.")
	return I18n.t("General: one step straight, inside the palace.")


## Why a move was refused, from rules.gd's reasons; "" is not a refusal.
static func refusal(why: String) -> String:
	match why:
		"over": return I18n.t("The game is over.")
		"reach": return I18n.t("That piece cannot go there.")
		"nowhere": return I18n.t("That piece has nowhere to go now.")
		"own": return I18n.t("You already have a piece there.")
		"leg": return I18n.t("A piece stands on the horse's leg.")
		"eye": return I18n.t("A piece stands on the elephant's eye.")
		"river": return I18n.t("An elephant never crosses the river.")
		"palace": return I18n.t("That piece stays inside the palace.")
		"screen": return I18n.t("The cannon needs exactly one piece to jump over.")
		"between": return I18n.t("A piece is in the way.")
		"facing": return I18n.t("The generals would face each other.")
		"open": return I18n.t("Your general would be open there.")
		"empty": return I18n.t("That point is empty.")
		"theirs": return I18n.t("That piece is theirs.")
	return I18n.t("That move is not allowed.")


## One line for a hint's kind, from ai.gd: a fact about the board, checked there.
static func hint_why(kind_name: String, in_check: bool = false) -> String:
	if in_check and kind_name != "mate":
		return I18n.t("This move answers the check.")
	match kind_name:
		"crossing": return I18n.t("This is the move that works here. Play it and see how they answer.")
		"mate": return I18n.t("This move gives checkmate.")
		"take": return I18n.t("This move wins a piece.")
		"safe": return I18n.t("This move saves a piece that would be lost.")
		"check": return I18n.t("This move gives check.")
	return I18n.t("Looking ahead, the computer found nothing better.")


## A crossing's wrong check, answered: the sentence says how the reply defeats it.
static func why_failed(kind_name: String) -> String:
	match kind_name:
		"step": return I18n.t("The general steps out. Undo takes it back.")
		"take": return I18n.t("They take the piece. Undo takes it back.")
	return I18n.t("They block the line. Undo takes it back.")


## The computer's move, said plainly: what it took.
static func computer_note(name: String, took_kind: String) -> String:
	return I18n.t("%s took a piece: %s.") % [name, took_kind] if took_kind != "" else ""
