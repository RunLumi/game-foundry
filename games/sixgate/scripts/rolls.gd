extends Control
## The latest rolls, newest first, beside the die while there is nothing to choose: a small
## die for each, with the mark of the side that rolled it. Read from the game's own log, so
## it is right after a restart too. Not a control; the dice record behind "?" has the totals.

const R = preload("res://scripts/rules.gd")
const Die = preload("res://scripts/die.gd")
const Board = preload("res://scripts/board.gd")

const MOST := 8
const FACE := 34.0
const GAP := 9.0

var st: Dictionary = {}
var pal: Dictionary = {}
var _seen: Array = []  # [[side, face], …], oldest first
var _of := []  # which game and how many rolls _seen was read from


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Every roll of a game: [side, face], oldest first.
static func all(game: Dictionary) -> Array:
	var out: Array = []
	var at := R.replay(R.config(game), [])
	for entry in game["log"]:
		at = R.roll(at) if int(entry) == R.ROLL else R.move(at, int(entry))
		if int(entry) == R.ROLL:
			out.append([int(at["last"]["side"]), int(at["last"]["die"])])
	return out


## `side_name` says a side's name; the rolls are also there for a screen reader.
func show_game(game: Dictionary, palette: Dictionary, side_name: Callable) -> void:
	st = game
	pal = palette
	var key := [R.config(game), int(game["rolls"])]
	if key != _of:
		if not _of.is_empty() and _of[0] == key[0] and _of[1] + 1 == key[1]:
			_seen.append([int(game["last"]["side"]), int(game["last"]["die"])])
		else:
			_seen = all(game)
		_of = key
	var spoken: Array = []
	for i in range(_seen.size() - 1, maxi(-1, _seen.size() - 1 - MOST), -1):
		spoken.append("%s %d" % [side_name.call(_seen[i][0]), _seen[i][1]])
	accessibility_name = "" if spoken.is_empty() else "%s. %s" % [tr("Small dice: the latest rolls, newest first"), ", ".join(spoken)]
	queue_redraw()


func shown() -> Array:
	var room := maxi(0, int((size.x + GAP) / (FACE + GAP)))
	var out := _seen.slice(maxi(0, _seen.size() - mini(room, MOST)))
	out.reverse()
	return out


func _draw() -> void:
	if pal.is_empty():
		return
	var list := shown()
	var rtl := is_layout_rtl()
	for i in list.size():
		var x := i * (FACE + GAP)
		var at := Vector2(size.x - x - FACE if rtl else x, size.y / 2.0 - FACE * 0.72)
		Die.paint(self, Rect2(at, Vector2(FACE, FACE)), list[i][1], pal["die"], pal["pip"], pal["soft"], 1.5)
		Board.paint_token(self, at + Vector2(FACE / 2.0, FACE + 9.0), 8.0, list[i][0], pal)
