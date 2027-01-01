extends RefCounted
## Puts the game into a known state for captures: "level111" (empty), "mid111" (half done), "drag111"
## (a finger is drawing), "solved111", "loose369" (all joined, squares left), "hint111", "wrong111" (a
## mistake shown), "cross111" (a hint that crosses squares out), "why111", "books", "book1", "daily",
## "menu", "help", "language". Numbers count all boards from 1. A locale may come first, as in
## "de+mid111"; "large+" and "contrast+" switch settings on, "done24+" marks boards as done.

const Boards = preload("res://scripts/boards.gd")
const Display = preload("res://scripts/display.gd")
const Hints = preload("res://scripts/hints.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Rules = preload("res://scripts/rules.gd")


static func show(g: Control, request: String) -> void:
	var parts := request.split("+")
	for part in parts.slice(0, parts.size() - 1):
		if part == "large":
			Display.set_large_text(true)
		elif part == "contrast":
			Display.set_high_contrast(true)
		elif part.begins_with("done"):
			for k in int(part.trim_prefix("done")):
				Milestones.record(str(Boards.START + k), Boards.COUNT)
		else:
			g.set_language(part)
	g.relocalize()
	var last := parts[parts.size() - 1]
	var word := last.rstrip("0123456789")
	var number := int(last.trim_prefix(word))
	match word:
		"daily":
			g.open_daily()
		"menu":
			g.sheets.open_menu()
		"help":
			g.sheets.open_help(g.help_button)
		"language":
			g.sheets.open_language()
		"books":
			g.sheets.open_books(g.board_button)
		"book":
			g.sheets.open_book(number, g.board_button)
		_:
			_board(g, maxi(1, number), word)


static func _board(g: Control, number: int, kind: String) -> void:
	g.open_board(number - 1)
	g._restart()
	var answer: Array = g.level["answer"]
	match kind:
		"mid", "drag":
			for k in answer.size():
				if k < ceili(answer.size() * 0.5):
					stroke(g, answer[k])
			var next: Array = answer[ceili(answer.size() * 0.5)]
			stroke(g, next.slice(0, maxi(2, next.size() * 2 / 3)), kind == "mid")
		"solved":
			for cells in answer:
				stroke(g, cells)
		"loose":
			_loose(g)
		"hint", "why", "cross":
			for k in answer.size() * 9:
				var hint := Hints.next_hint(g.level, g.state["lines"])
				if kind == "hint" and k >= 2 or not hint["crossed"].is_empty() or hint["kind"] != "reveal":
					break
				stroke(g, hint["path"])
			g._hint()
			if kind == "why":
				g.sheets.open_help(g.help_button)
		"wrong":
			stroke(g, answer[0])
			wrong_step(g)
			g._hint()


## Draws along squares as a finger does.
static func stroke(g: Control, cells: Array, lift: bool = true) -> void:
	g.press(cells[0])
	for cell in cells.slice(1):
		g.drag(cell)
	if lift:
		g.lift()


## Draws one line a square off its right way. Returns the squares drawn.
static func wrong_step(g: Control) -> Array:
	var at := Rules.owners(g.level, g.state["lines"])
	for k in g.level["answer"].size():
		var right: Array = g.level["answer"][k]
		if Rules.is_joined(g.state["lines"][k]):
			continue
		for q in g.level["near"][right[0]]:
			if at[q] < 0 and q != right[1]:
				stroke(g, [right[0], q])
				return [right[0], q]
	return []


## Joins every line by a shortest free way where that leaves squares over.
static func _loose(g: Control) -> void:
	for k in g.level["stops"].size():
		var way := shortest(g.level, g.state["lines"], k)
		if not way.is_empty():
			stroke(g, way)


static func shortest(level: Dictionary, lines: Array, k: int) -> Array:
	var at := Rules.owners(level, lines)
	var from: int = level["stops"][k][0]
	var to: int = level["stops"][k][1]
	var came := {from: -1}
	var todo := [from]
	while not todo.is_empty():
		var c: int = todo.pop_front()
		for q in level["near"][c]:
			if came.has(q) or at[q] >= 0 and q != to:
				continue
			came[q] = c
			todo.append(q)
	if not came.has(to):
		return []
	var out := [to]
	while out[-1] != from:
		out.append(came[out[-1]])
	out.reverse()
	return out
