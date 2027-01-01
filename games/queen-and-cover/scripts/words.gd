extends RefCounted
## Every sentence the play screen says, as complete English sentences for I18n.t. Host is main.gd.

const I18n = preload("res://scripts/i18n.gd")
const Sim = preload("res://scripts/sim.gd")

const NAMES := {"nilu": "Nilu", "homi": "Homi", "tara": "Tara"}
const FACES := {"nilu": 0, "homi": 1, "tara": 2}
const TURN := {true: "Your turn. The cream pieces are yours.", false: "Your turn. The black pieces are yours."}
const TWO_TURN := {true: "%s plays. The cream pieces, please.", false: "%s plays. The black pieces, please."}
const HINTS := {
	"win": "This stroke ends the board.",
	"cover": "This piece goes in and covers the queen.",
	"queen": "The queen goes in. Then she needs a cover.",
	"two": "Two pieces go in. Leave the line as it is.",
	"bank": "Off the far side and in. Leave the line as it is.",
	"in": "This piece goes in. Leave the line as it is.",
	"break": "Straight at the circle, and hard.",
	"none": "No good stroke from here. This one only changes the board.",
}


static func name_of(h, side: int) -> String:
	if h.rival() != "":
		return I18n.t("You") if side == 0 else NAMES[h.rival()]
	if h.is_two():
		return I18n.t("Player 1") if side == 0 else I18n.t("Player 2")
	return I18n.t("You")


static func sentence(h) -> String:
	var t = h.table
	if t.over:
		return _over(h)
	if h.phase == "aim":
		if h.said != "":
			return I18n.t(HINTS[h.said])
		if h.took_back and h.is_two():
			return whose(h)  # it is the turn of whoever played that stroke
		if h.took_back:
			return I18n.t("All back. Your last line is still in the powder.")
		if t.strokes == 0:
			if h.is_new():
				return I18n.t("Drag on the board to aim. Then tap Shoot.")
			return I18n.t("Clear the board in as few strokes as you can.") if h.is_alone() else whose(h)
	if h.phase == "roll":
		return I18n.t("%s plays.") % name_of(h, t.turn) if h.rival() != "" and t.turn == 1 else " "
	if t.last.is_empty():
		return whose(h) if h.phase == "aim" else I18n.t("%s looks for a line.") % name_of(h, t.turn)
	return _after(h)


## Whose turn it is, and with which pieces.
static func whose(h) -> String:
	var t = h.table
	if h.is_alone():
		return I18n.t("Pieces left: %d. Strokes: %d.") % [t.left(0), t.strokes]
	if h.is_two():
		return I18n.t(TWO_TURN[t.is_cream(t.turn)]) % name_of(h, t.turn)
	return I18n.t(TURN[t.is_cream(0)])


## What the last stroke did, and what comes now.
static func _after(h) -> String:
	var t = h.table
	var d: Dictionary = t.last
	var who := name_of(h, d["side"])
	var me: bool = h.rival() == "" or d["side"] == 0
	if d["foul"]:
		if not me:
			return I18n.t("%s lost the striker. Your turn.") % who
		return I18n.t("The striker went down, so a piece comes back.") if d["paid"] else I18n.t("The striker went down.")
	match d["queen"]:
		"up":
			return I18n.t("The queen is down. Now cover her with a piece.") if me else I18n.t("%s has the queen and needs a cover.") % who
		"covered":
			return I18n.t("The queen is covered. Shoot again.") if me else I18n.t("%s has covered the queen.") % who
		"back":
			return I18n.t("No cover, so the queen comes back.")
		"early":
			return I18n.t("First a piece, then the queen. She comes back.")
	if d["kept"]:
		return I18n.t("The last piece waits until the queen is covered.")
	if d["other"] > 0 and d["own"] == 0:
		return I18n.t("That piece was not yours. It stays down.") if me else I18n.t("%s pocketed one of yours. Your turn.") % who
	if d["again"]:
		return I18n.t("In it goes. Shoot again.") if me else I18n.t("%s pockets a piece and plays on.") % who
	if h.phase == "think":
		return I18n.t("%s looks for a line.") % name_of(h, t.turn)
	return whose(h)


static func _over(h) -> String:
	var t = h.table
	if h.is_alone():
		return I18n.t("The board is clear. Strokes: %d.") % t.strokes
	if h.rival() != "" and t.winner == 0:
		return I18n.t("You win this board.")
	return I18n.t("%s wins this board.") % name_of(h, t.winner)


## What the advised stroke does, as it was played through in mind. tests/test_flow.gd plays them.
static func reason(brain) -> String:
	var d: Dictionary = brain.best_does
	if d.get("won", false):
		return "win"
	match d["queen"]:
		"covered":
			return "cover"
		"up":
			return "queen"
	if d["own"] >= 2:
		return "two"
	if d["own"] == 1 and not d["foul"] and not d["kept"]:
		return "bank" if brain.best[5] else "in"
	return "break" if brain.best[3] < 0 and brain.best[4] < 0 and d["side"] >= 0 and brain.opening else "none"


## The main button.
static func action(h) -> String:
	return I18n.t("Result") if h.phase == "over" else I18n.t("Shoot")


# ── the plates ──────────────────────────────────────────────────────────────
static func plates(h) -> Array:
	var t = h.table
	if h.is_alone():
		return [{"name": I18n.t("Strokes: %d") % t.strokes, "face": -1, "cream": true, "left": t.left(0), "of": 18, "queen": t.queen == t.COVERED, "points": "", "turn": true}]
	var out: Array = []
	for side in [1, 0] if h.rival() != "" else [0, 1]:
		out.append({"name": name_of(h, side), "face": FACES.get(h.rival(), -1) if side == 1 else -1, "cream": t.is_cream(side), "left": t.left(side), "of": 9,
			"queen": t.queen == t.COVERED and t.queen_by == side, "points": str(h.data["points"][side]) if int(h.data["target"]) > 1 else "", "turn": t.turn == side and not t.over})
	return out


static func spoken_plates(h) -> String:
	var out: PackedStringArray = []
	for p in h.plates.plates:
		out.append("%s: %s" % [p["name"], I18n.t("Pieces left: %d") % p["left"]])
	return ". ".join(out)


## The board for a screen reader: who plays what, and how the line lies.
static func board(h) -> String:
	return I18n.t("Carrom board") + ". " + whose(h)
