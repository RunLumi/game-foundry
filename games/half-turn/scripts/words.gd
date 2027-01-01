extends RefCounted
## Every sentence the play screen says, as complete English sentences for I18n.t. Host is main.gd.

const I18n = preload("res://scripts/i18n.gd")
const Board = preload("res://scripts/board.gd")
const Boards = preload("res://scripts/boards.gd")

const DONE := ["Half a turn, and nothing has changed.", "Every paper turns and still fits.", "The board is covered, and every pin holds."]
## What the game says when a tap cannot do what was meant, and what the hint says.
const SAID := {
	"nopin": "Tap a pin first. Then tap the squares for its paper.",
	"home": "This square lies under the pin. It stays.",
	"off": "No room here: the twin square would be off the board.",
	"pinned": "No room here: another pin holds this square or its twin.",
	"take": "This square belongs to another paper.",
	"look": "Which pin can reach this square and its twin?",
	"only": "Only this pin has room for that square and its twin.",
	"pin": "That square belongs to this pin.",
}


static func sentence(h) -> String:
	if h.solved:
		return I18n.t(DONE[h.index % DONE.size()])
	if SAID.has(h.said):
		return I18n.t(SAID[h.said])
	if not h.astray.is_empty():
		return I18n.t("A piece has come away from its pin. Join it up, or tap it away.")
	if h.own.size() == h.board["home"].size() and h.index < Boards.FIRST.size():
		return I18n.t(Boards.FIRST[h.index])
	if h.chosen < 0 and h.own.size() == h.board["home"].size():
		return I18n.t("Tap a pin first. Then tap the squares for its paper.")
	return I18n.t("Squares left: %d.") % Board.left(h.board, h.own)


static func place(h) -> String:
	return "%s · %d" % [I18n.t(Boards.PARTS[Boards.part_of(h.index)]), Boards.number(h.index)]


## A square in words, for screen readers.
static func square(h, at: Vector2i) -> String:
	var out: PackedStringArray = [I18n.t("Row %d, column %d") % [at.y + 1, at.x + 1]]
	var who: int = h.own.get(at, -1)
	if who < 0:
		out.append(I18n.t("empty"))
	elif h.board["home"].has(at):
		out.append(I18n.t("pin %d") % (who + 1))
	else:
		out.append(I18n.t("paper of pin %d") % (who + 1))
	if who >= 0 and who == h.chosen:
		out.append(I18n.t("chosen"))
	if h.astray.has(at):
		out.append(I18n.t("away from its pin"))
	return ", ".join(out)
