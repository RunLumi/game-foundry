extends RefCounted
## The sentences of the play screen: the status line, what just happened, the result and the
## reason behind a hint. `h` is the play screen (main.gd).

const R = preload("res://scripts/rules.gd")
const Palette = preload("res://scripts/palette.gd")


static func _you(h, side: int) -> bool:
	return h.is_person(side) and h.persons() == 1


static func result(h) -> String:
	var w := R.winner(h.st)
	return h.tr("You win.") if _you(h, w) else h.tr("%s wins.") % h.side_name(w)


static func reason(h) -> String:
	return h.tr("All %d tokens are home.") % h.st["n"]


## What the last roll or move was, in one short sentence. "" when it needs no words.
static func note(h, last: Dictionary) -> String:
	if last.is_empty():
		return ""
	var side: int = last["side"]
	var you := _you(h, side)
	var who: String = h.side_name(side)
	match last["kind"]:
		"forfeit":
			return h.tr("Three sixes in a row: you lose the turn.") if you else h.tr("Three sixes in a row: %s loses the turn.") % who
		"stuck":
			return h.tr("You rolled a %d: no move.") % last["die"] if you else h.tr("%s rolled a %d: no move.") % [who, last["die"]]
		"roll":
			if last["die"] == 6:
				return h.tr("A six! Your gate is open.") if you else h.tr("%s rolled a six.") % who
			return ""
		"move":
			if R.is_over(h.st):
				return ""
			if not last["captured"].is_empty():
				var hit: int = last["captured"][0][0]
				if you:
					return h.tr("You sent %s back to the yard.") % h.side_name(hit)
				if _you(h, hit):
					return h.tr("%s sent you back to the yard.") % who
				return h.tr("%s sent %s back to the yard.") % [who, h.side_name(hit)]
			if last["what"] == "home":
				return h.tr("One of your tokens is home.") if you else h.tr("%s has a token home.") % who
			if last["die"] == 6:
				return h.tr("A six: you roll again.") if you else h.tr("A six: %s rolls again.") % who
	return ""


static func _coach_line(h) -> String:
	var bits := int(h.data["coach"])
	var side: int = h.st["turn"]
	if not h.is_person(side) or h.busy != "":
		return ""
	if h.st["die"] == 0:
		if bits & Palette.COACH_BITS["roll"] == 0:
			return Palette.COACH["roll"]
		if bits & Palette.COACH_BITS["gate"] == 0 and bits & Palette.COACH_BITS["move"] != 0 and h.st["pos"][side].has(R.YARD) and h.note == "":
			return Palette.COACH["gate"]
	elif bits & Palette.COACH_BITS["move"] == 0:
		return Palette.COACH["move"]
	return ""


static func status(h) -> String:
	if R.is_over(h.st):
		return result(h)
	if h.warn != "":
		return h.warn
	if h.hint_token >= 0:
		return h.tr("Try the dashed ring. Tap ? for why.")
	var coach := _coach_line(h)
	if coach != "":
		return h.tr(coach)
	if h.note != "":
		return h.note
	var side: int = h.st["turn"]
	var who: String = h.side_name(side)
	if not h.is_person(side):
		return h.tr("%s is playing.") % who
	if h.st["die"] == 0:
		return h.tr("Your roll.") if _you(h, side) else h.tr("%s to roll.") % who
	return h.tr("Your move.") if _you(h, side) else h.tr("%s to move.") % who


## Records what the coach has taught: a roll, a chosen move, and a token through the gate.
static func mark_coach(h, what: String) -> void:
	h.data["coach"] = int(h.data["coach"]) | int(Palette.COACH_BITS[what])


## Why the hint is the move it is, in one sentence.
static func hint_why(h, kind: String) -> String:
	match kind:
		"only":
			return h.tr("It is the only token that can move.")
		"home":
			return h.tr("It brings a token home with the exact roll.")
		"capture":
			return h.tr("It lands on another colour and sends that token back to its yard.")
		"escape":
			return h.tr("It steps out of reach of a token that could have landed on it.")
		"enter":
			return h.tr("It uses the six to bring a new token through the gate.")
		"safe":
			return h.tr("It lands where no one can capture it.")
		"block":
			return h.tr("It joins your other token, and together they block the square.")
	return h.tr("Nothing better is on offer, so it moves the token that risks least.")
