extends RefCounted
## Every sentence the play screen says, as complete English sentences for I18n.t. Host is main.gd.

const I18n = preload("res://scripts/i18n.gd")
const R = preload("res://scripts/rules.gd")

## The pieces of music, one for each chapter; shown in the header as "Ode to Joy · 3".
const TITLES := ["Ode to Joy", "Minuet in G", "Cradle Song", "Für Elise", "Gymnopédie No. 1", "Turkish March"]
## Names of people are not translated.
const COMPOSERS := ["Ludwig van Beethoven, 1824", "Christian Petzold, 1725", "Johannes Brahms, 1868", "Ludwig van Beethoven, 1810", "Erik Satie, 1888", "Wolfgang Amadeus Mozart, 1783"]


## What a piece is called; the order follows furniture.gd.
static func piece_name(kind: int, variant: int) -> String:
	match kind:
		0: return I18n.t("Piano")
		1: return [I18n.t("Armchair"), I18n.t("Plant"), I18n.t("Stool"), I18n.t("Lamp")][variant % 4]
		2: return [I18n.t("Sofa"), I18n.t("Gramophone"), I18n.t("Table")][variant % 3]
		3: return [I18n.t("Bed"), I18n.t("Bookcase"), I18n.t("Table")][variant % 3]
		4: return I18n.t("Long table") if variant % 2 == 0 else I18n.t("Long sofa")
		5: return I18n.t("Bookcase") if variant % 2 == 0 else I18n.t("Long table")
	return I18n.t("Corner sofa")


## One line for a room that has not been touched; the first room of a chapter says what is new.
static func opening(i: int) -> String:
	if i % R.PER_CHAPTER == 0:
		match R.chapter_of(i):
			0: return I18n.t("Get the piano to the door. The marked piece goes first.")
			1: return I18n.t("Bigger rooms, more furniture. The piano still wants the door.")
			2: return I18n.t("Pillars hold the house up. They stay where they are.")
			3: return I18n.t("Corner sofas slide like the rest. They never turn.")
			4: return I18n.t("Long pieces today. Clear their way early.")
			5: return I18n.t("The old houses. Take your time; nobody is waiting.")
	return I18n.t("Get the piano to the door.")


static func sentence(h) -> String:
	if h.warn != "":
		return h.warn
	if h.cleared():
		return result(h.moves.size(), int(h.room["min"]))
	if h.hint_line != "":
		return h.hint_line
	if h.sel >= 0:
		return I18n.t("Tap a dot, or drag the piece.")
	if h.moves.is_empty():
		return opening(h.room["i"])
	return I18n.t("Moves so far: %d") % h.moves.size()


static func result(n: int, least: int) -> String:
	if n <= least:
		return I18n.t("Out in %d. Nobody could do it in fewer.") % n
	return I18n.t("Out in %d. It can be done in %d.") % [n, least]


## A hint's first word is only the distance.
static func distance(n: int) -> String:
	return I18n.t("One more move and it is out.") if n == 1 else I18n.t("Fewest moves from here: %d. Hint again shows the next.") % n


static func next_move(name: String, n: int) -> String:
	return I18n.t("%s, along the arrow. That one is the last.") % name if n == 1 else I18n.t("%s, along the arrow. After that: %d.") % [name, n - 1]
