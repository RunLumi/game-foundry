extends RefCounted
## Every sentence the play screen says, as complete English sentences for I18n.t. Host is main.gd.

const I18n = preload("res://scripts/i18n.gd")
const Room = preload("res://scripts/room.gd")
const Rooms = preload("res://scripts/rooms.gd")

const DONE_ONE := ["The cat is awake.", "Good morning, cat.", "The cat has its sun. It asks for nothing else."]
const DONE_MORE := ["Everybody is awake.", "Good morning, everybody.", "The whole room has its morning."]
const DONE_BABY := ["The cat is awake. The baby is still asleep."]
## Where the light comes in, by its direction, for screen readers.
const FROM := ["Window on the left", "Window at the top", "Window on the right", "Window at the bottom"]
## What a tap on something says.
const ABOUT := {
	"#": "Furniture stops the light.",
	"C": "The cat wants sun. The light ends here.",
	"F": "Flowers want sun too. The light goes right through them.",
	"B": "The baby is asleep. Keep the light away from the cradle.",
	"/": "Mirrors with nails stay as they are.", "\\": "Mirrors with nails stay as they are.",
	"s": "Glass lets the light through and turns it as well.", "z": "Glass lets the light through and turns it as well.",
}
const HINTS := {
	"take": "This mirror is not in its place yet.",
	"turn": "This is the right square. Turn the mirror.",
	"row": "A mirror belongs somewhere in this row.",
	"column": "A mirror belongs somewhere in this column.",
	"put": "A mirror belongs here.",
}


static func sentence(h) -> String:
	if h.solved:
		var lines: Array = DONE_BABY if not Room.squares(h.room, ["B"]).is_empty() else DONE_ONE if Room.squares(h.room, ["C", "F"]).size() == 1 else DONE_MORE
		return I18n.t(lines[h.index % lines.size()])
	if h.said.begins_with("about "):
		return I18n.t(ABOUT[h.said.trim_prefix("about ")])
	if h.said == "full":
		return I18n.t("No mirror left. Pull one here, or take one back.")
	if HINTS.has(h.said):
		return I18n.t(HINTS[h.said])
	if Room.baby_lit(h.room, h.lit):
		return I18n.t("The light has woken the baby. Find another way.")
	var left: int = h.room["n"] - h.mirrors.size()
	if h.mirrors.is_empty() and Rooms.number(h.index) <= 3:
		return I18n.t(Rooms.NEW[Rooms.part_of(h.index)])
	if left == 0:
		return I18n.t("All mirrors are in the room. Turn one, or move it.")
	return I18n.t("Mirrors left: %d.") % left


static func place(h) -> String:
	return "%s · %d" % [I18n.t(Rooms.PARTS[Rooms.part_of(h.index)]), Rooms.number(h.index)]


## A square in words, for screen readers.
static func square(h, at: Vector2i) -> String:
	var out: PackedStringArray = [I18n.t("Row %d, column %d") % [at.y + 1, at.x + 1]]
	match Room.letter(h.room, at):
		"#":
			out.append(I18n.t("furniture"))
		"C":
			out.append(I18n.t("cat"))
		"F":
			out.append(I18n.t("flowers"))
		"B":
			out.append(I18n.t("baby"))
		"/", "\\":
			out.append(I18n.t("mirror with nails") + ", " + _leaning(Room.letter(h.room, at) == "/"))
		"s", "z":
			out.append(I18n.t("glass") + ", " + _leaning(Room.letter(h.room, at) == "s"))
		_:
			out.append(I18n.t("mirror") + ", " + _leaning(h.mirrors[at] == Room.SLASH) if h.mirrors.has(at) else I18n.t("empty"))
	out.append(I18n.t("in the light") if h.lit.has(at) else I18n.t("in the dark"))
	for w in h.room["sun"]:
		if Vector2i(w[0], w[1]) == at:
			out.append(I18n.t(FROM[w[2]]))
	return ", ".join(out)


## A screen reader may pass over "/" and "\", so the way a mirror stands is said in words.
static func _leaning(slash: bool) -> String:
	return I18n.t("rising to the right") if slash else I18n.t("falling to the right")
