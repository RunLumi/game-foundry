extends RefCounted
## Every sentence the play screen says, as complete English sentences for I18n.t. Host is main.gd.

const I18n = preload("res://scripts/i18n.gd")
const Garden = preload("res://scripts/garden.gd")
const Gardens = preload("res://scripts/gardens.gd")

## Said at the start of the first gardens, one thing at a time.
const FIRST := [
	"Drag the pumpkin to the hole. The badger does the walking.",
	"Tap a pumpkin to see where it can go.",
	"The badger can only push, never pull.",
]
const DONE := ["All in. The cellar lights up.", "Every pumpkin is home.", "Home, dry and glowing.", "That was the last one. Good night, garden."]
const SAID := {
	"picked": "Tap a dot, and the badger rolls it there.",
	"held": "The badger cannot move this one from where it stands.",
	"far": "The badger cannot get there now.",
	"no": "It cannot be rolled there now.",
	"badger": "Tap a free square, and the badger walks there.",
	"stuck": "This pumpkin cannot reach a hole any more. Undo helps.",
	"think": "The badger is thinking.",
	"which": "This pumpkin is next.",
	"where": "Roll it to the ring.",
	"back": "Not possible from here. Tap Hint again to go back.",
}


static func sentence(h) -> String:
	if h.solved:
		return I18n.t(DONE[h.index % DONE.size()])
	if SAID.has(h.said):
		return I18n.t(SAID[h.said])
	if Garden.stuck(h.garden, h.boxes):
		return I18n.t(SAID["stuck"])
	if h.index < FIRST.size() and h.past.is_empty():
		return I18n.t(FIRST[h.index])
	return I18n.t("In the cellar: %d of %d") % [Garden.count(h.boxes & h.garden["goals"]), Garden.count(h.garden["goals"])]


static func place(h) -> String:
	return "%s · %d" % [I18n.t(Gardens.PARTS[Gardens.part_of(h.index)]), Gardens.number(h.index)]


## A square in words, for screen readers.
static func square(h, bit: int) -> String:
	var at := Garden.at(bit)
	var out: PackedStringArray = [I18n.t("Row %d, column %d") % [at.y + 1, at.x + 1]]
	var hole: bool = bit & h.garden["goals"] != 0
	if bit & h.boxes:
		out.append(I18n.t("pumpkin in the cellar") if hole else I18n.t("pumpkin"))
		if bit == h.picked:
			out[-1] = I18n.t("%s, selected") % out[-1]
	elif hole:
		out.append(I18n.t("hole"))
	if bit == h.man:
		out.append(I18n.t("badger"))
	elif not bit & h.boxes and not hole:
		out.append(I18n.t("empty"))
	if bit in h.ring():
		out.append(I18n.t("Hint"))
	if bit & h.boxes & Garden.stuck(h.garden, h.boxes):
		out.append(I18n.t("stuck"))
	if h.picked and h.trips.has(bit):
		out.append(I18n.t("can be reached"))
	return ", ".join(out)
