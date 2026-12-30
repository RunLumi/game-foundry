extends RefCounted
## Every sentence the play screen says, as complete English sentences for I18n.t. The sentence line
## picks one by priority: refusal, game over, check, note, hint, the selected piece, then the
## knot's goal or whose move it is. Host is main.gd.

const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")
const Problems = preload("res://scripts/problems.gd")

## The chapter names, in order; shown in the header as "First fittings 1".
const KNOT_TITLES := ["First fittings", "From the pocket", "Turned over", "Two moves", "Give one up", "Three moves"]


## The chapter's promise, one sentence per chapter.
static func goal(chapter: int) -> String:
	match chapter:
		0: return I18n.t("Checkmate in one move.")
		1: return I18n.t("Checkmate in one move. Only a piece from your pocket does it.")
		2: return I18n.t("Checkmate in one move. Only one choice of turning over works.")
		3: return I18n.t("Checkmate by your second move.")
		4: return I18n.t("Checkmate by your second move. Give one piece up first.")
	return I18n.t("Checkmate by your third move.")


## What the sentence line says now, given the host's marks and state.
static func sentence(h) -> String:
	if h.warn != "":
		return h.warn
	if h.in_position():
		return h.note if h.note != "" else _knot_sentence(h)
	if h.over():
		return over_line(h)
	# Check comes before what was just taken: it is what the player has to answer.
	if h.sel < 0 and h.hint_why == "" and not h.computers_turn() and not h.checkers.is_empty():
		return I18n.t("Check. Move the king, block the line or take the piece.")
	if h.note != "":
		return h.note
	if h.hint_why != "":
		return h.hint_why
	if h.sel >= 0 and h.sel < 81:
		return move_line(int(h.st["board"][h.sel]))
	if h.sel >= 81:
		return move_line(h.sel - 81 + (int(h.st["turn"]) << 4))
	return turn_line(h)


static func _knot_sentence(h) -> String:
	if h.sel >= 0 and h.sel < 81:
		return move_line(int(h.st["board"][h.sel]))
	if h.sel >= 81:
		return move_line(h.sel - 81 + (int(h.st["turn"]) << 4))
	if h.hint_why != "":
		return h.hint_why
	if h.pos_index == 0:
		return I18n.t("Put the gold from your pocket in front of the king.")
	return goal(Problems.chapter_of(h.pos_index))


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
			return I18n.t("Checkmate. The king cannot escape.")
		"stuck":
			return I18n.t("The side to move has no legal move.")
		"perpetual":
			return I18n.t("One side gave check with every move, and that loses.")
		"repeat":
			return I18n.t("The same position came up for the fourth time.")
	return I18n.t("The game reached 500 moves.")


## Game over: who won, and why.
static func over_line(h) -> String:
	var mine: bool = int(h.st["winner"]) == h.my_side() and not h.data["two"]
	match str(h.st["over"]):
		"mate":
			return I18n.t("Checkmate. You win.") if mine else I18n.t("Checkmate. %s wins.") % (h.side_name(int(h.st["winner"])) if h.data["two"] else h.opponent())
		"stuck":
			return I18n.t("No legal move. You win.") if mine else I18n.t("No legal move. %s wins.") % (h.side_name(int(h.st["winner"])) if h.data["two"] else h.opponent())
		"perpetual":
			return I18n.t("Perpetual check. You win.") if mine else I18n.t("Perpetual check. %s wins.") % (h.side_name(int(h.st["winner"])) if h.data["two"] else h.opponent())
		"repeat":
			return I18n.t("Draw by repetition.")
	return I18n.t("Draw. The game reached 500 moves.")


## The name of the piece in its own words, unturned: "Silver".
static func kind(base: int) -> String:
	match base:
		1: return I18n.t("Pawn")
		2: return I18n.t("Lance")
		3: return I18n.t("Knight")
		4: return I18n.t("Silver")
		5: return I18n.t("Gold")
		6: return I18n.t("Bishop")
		7: return I18n.t("Rook")
	return I18n.t("King")


## How a piece (a value with its side bit) moves, one sentence, for the selected piece.
static func move_line(v: int) -> String:
	var raw := v & 15
	var turned := raw >= 9
	if not turned:
		match raw:
			1: return I18n.t("Pawn: one step forward, and it takes the same way.")
			2: return I18n.t("Lance: any distance forward.")
			3: return I18n.t("Knight: two forward and one sideways, jumping.")
			4: return I18n.t("Silver: one step, forward or diagonal.")
			5: return I18n.t("Gold: one step, not diagonally back.")
			6: return I18n.t("Bishop: any distance diagonally.")
			7: return I18n.t("Rook: any distance straight.")
			8: return I18n.t("King: one step in any direction.")
	match raw - 8:
		1, 2, 3, 4: return I18n.t("Turned over, it moves like a gold.")
		6: return I18n.t("Turned over bishop: any distance diagonally, and one step straight.")
		7: return I18n.t("Turned over rook: any distance straight, and one step diagonally.")
	return move_line(raw - 8)


## Why a move was refused, from rules.gd's reasons; "" is not a refusal.
static func refusal(why: String) -> String:
	match why:
		"over": return I18n.t("The game is over.")
		"reach": return I18n.t("That piece cannot go there.")
		"nowhere": return I18n.t("That piece has nowhere to go now.")
		"own": return I18n.t("You already have a piece there.")
		"open": return I18n.t("Your king would be open there.")
		"file": return I18n.t("That file already has a pawn of yours.")
		"stuck": return I18n.t("A piece put there could never move again.")
		"pawn_mate": return I18n.t("A pawn may not be put down to give checkmate at once.")
		"empty": return I18n.t("That square is empty.")
		"theirs": return I18n.t("That piece is theirs.")
		"pocket": return I18n.t("No empty square lets that piece go there.")
	return I18n.t("That move is not allowed.")


## One line for a hint's kind, from ai.gd: a fact about the board, checked there.
static func hint_why(kind_name: String, in_check: bool = false) -> String:
	if in_check and kind_name != "mate":
		return I18n.t("This move answers the check.")
	match kind_name:
		"knot": return I18n.t("This is the move that works here. Play it and see how they answer.")
		"mate": return I18n.t("This move gives checkmate.")
		"take": return I18n.t("This move wins a piece.")
		"safe": return I18n.t("This move saves a piece that would be lost.")
		"check": return I18n.t("This move gives check.")
		"turn": return I18n.t("This move turns the piece over where it is safe.")
	return I18n.t("Looking ahead, the computer found nothing better.")


## A knot's wrong check, answered: the sentence says how the reply defeats it.
static func why_failed(kind_name: String) -> String:
	match kind_name:
		"step": return I18n.t("The king steps out. Undo takes it back.")
		"take": return I18n.t("They take the piece. Undo takes it back.")
	return I18n.t("They put something in between. Undo takes it back.")


## The computer's move, said plainly: what it took, or that it turned a piece over.
static func computer_note(name: String, took_kind: String, turned: bool) -> String:
	if took_kind != "":
		return I18n.t("%s took a piece: %s.") % [name, took_kind]
	if turned:
		return I18n.t("%s turned a piece over.") % name
	return ""
