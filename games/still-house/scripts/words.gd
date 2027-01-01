extends RefCounted
## Every sentence the play screen says, as complete English sentences for I18n.t. Host is main.gd.

const I18n = preload("res://scripts/i18n.gd")
const Board = preload("res://scripts/board.gd")
const Boards = preload("res://scripts/boards.gd")

const DONE := ["Not a breath of wind. The house is still.", "Every room has its screens, and the air stands still.", "The wind has nowhere left to run."]
## What the game says when a tap cannot do what was meant, and what the hint says.
const SAID := {
	"beside": "No screen here: two screens never stand side by side.",
	"take": "This screen does not belong here.",
	"unmark": "This mark is mistaken. A screen belongs here.",
	"look_room": "Look at this room and its number.",
	"look_line": "Look along this line of open floor.",
	"look": "Look at this square.",
	"room": "Every way to fill this room puts a screen here.",
	"wind": "Without a screen here, the wind runs through three rooms.",
	"ahead": "Looking a step ahead, a screen belongs on this square.",
	"answer": "A screen belongs on this square.",
}


static func sentence(h) -> String:
	if h.solved:
		return I18n.t(DONE[h.index % DONE.size()])
	if SAID.has(h.said):
		return I18n.t(SAID[h.said])
	if not h.shut_in.is_empty():
		return I18n.t("Part of the floor is shut in. Open a way to it.")
	if not h.too_many.is_empty():
		return I18n.t("A room holds more screens than its number.")
	if h.own.is_empty() and h.index < Boards.FIRST.size():
		return I18n.t(Boards.FIRST[h.index])
	if not h.winds.is_empty():
		return I18n.t("Winds left: %d.") % h.winds.size()
	return I18n.t("Rooms still short of their number: %d.") % short(h)


## How many numbered rooms do not hold their number yet.
static func short(h) -> int:
	var n := 0
	for r in h.board["rooms"].size():
		if not Board.met(h.board, h.own, r):
			n += 1
	return n


static func place(h) -> String:
	return "%s · %d" % [I18n.t(Boards.PARTS[Boards.part_of(h.index)]), Boards.number(h.index)]


## A square in words, for screen readers.
static func square(h, at: Vector2i) -> String:
	var out: PackedStringArray = [I18n.t("Row %d, column %d") % [at.y + 1, at.x + 1]]
	var r: int = h.board["room"][at]
	var room: Dictionary = h.board["rooms"][r]
	if room["n"] >= 0:
		out.append(I18n.t("room %d, needs %d") % [r + 1, room["n"]])
	else:
		out.append(I18n.t("room %d, no number") % (r + 1))
	match h.own.get(at, 0):
		Board.SCREEN:
			out.append(I18n.t("screen"))
		Board.MARK:
			out.append(I18n.t("marked open"))
		_:
			out.append(I18n.t("empty"))
	if room["n"] >= 0 and room["at"].position == at:
		var has := Board.screens_in(h.board, h.own, r)
		if has == room["n"]:
			out.append(I18n.t("room full"))
		elif has > room["n"]:
			out.append(I18n.t("too many in room"))
	if not h.own.has(at) and h.plain.has(at):
		out.append(I18n.t("stays open"))
	if h.ringed.get("at", Vector2i(-1, -1)) == at or at in h.ringed.get("line", []) or h.ringed.get("room", -1) == r:
		out.append(I18n.t("hint"))
	if h.windy.has(at):
		out.append(I18n.t("in the wind"))
	if h.shut_in.has(at):
		out.append(I18n.t("shut in"))
	return ", ".join(out)
