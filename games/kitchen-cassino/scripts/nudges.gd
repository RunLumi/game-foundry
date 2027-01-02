extends RefCounted
## Return notes. NOTHING IS SCHEDULED BY THIS BUILD: the repository has no notification
## bridge, so the app never calls offer(), no permission is asked and no reminder switch is
## shown. The banks and their rules are here, tested, for a build that has a bridge.
##
## Two kinds, each only from what is really on the table: "peg" when a build of the player's
## is pegged there, "open_hand" when a hand was left in the middle. Lines are written by hand,
## carry no numbers, no score, no names of people and no guilt.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const I18n = preload("res://scripts/i18n.gd")

# i18n:begin
const PEG := [
	"The peg is still holding your cards.",
	"One clothes peg is on duty at the table. It has your build.",
	"Your build is where you clipped it.",
	"The washing is in. One peg stayed behind, on your cards.",
	"A peg is a patient thing. Your build can wait.",
	"Nobody has tidied the table. Your build is still pegged.",
	"Your peg is standing upright, being loyal.",
	"There is a peg on the oilcloth that answers to you.",
	"The cards you put aside for later are still clipped together.",
	"Your build has not moved. The peg saw to that.",
	"The peg has a good grip. Your cards are where you left them.",
	"Later has a peg on it, and it is yours.",
	"A small wooden guard is still standing over your build.",
	"Your build is on the cloth, peg and all.",
	"The peg would like a day off, once you take that build.",
	"Somebody clipped some cards together and went to make tea. It was you.",
	"The kitchen table kept your build for you.",
	"Wood, a spring and your cards, all still in place.",
	"The peg has not let go.",
	"Your pegged cards are keeping the table company.",
	"A build, a peg and a chair pushed back. That chair is yours.",
	"The clothes line is empty. This peg has a better job.",
]
const OPEN_HAND := [
	"The hand is still dealt.",
	"Cards on the oilcloth, chair pushed back. The game can wait.",
	"Your hand is where you left it, backs up.",
	"The deck is squared and the table is still laid.",
	"Somebody got up in the middle of a hand. The cards do not mind.",
	"The kettle has had time to boil. The hand is still on the table.",
	"The cards are exactly as you left them.",
	"A hand of Cassino, half played, on a checked cloth.",
	"The next card is yours whenever you sit down.",
	"Nothing has moved on the table, not even the crumbs.",
	"Your seat is free and your cards are waiting.",
	"The table is laid. Only the chair is empty.",
	"There is a game open at the kitchen table.",
	"Nobody has peeked. Your hand is still there.",
	"A card game does not go stale. Yours is on the cloth.",
	"The cards kept their places while you were out.",
	"One hand, paused at the good part.",
	"The cloth was wiped around your cards, not under them.",
	"Your turn at the table is still open.",
	"The hand you started has not gone anywhere.",
	"Pull up the chair when it suits you.",
	"Across the table, someone is politely looking at the ceiling.",
]
# i18n:end


## Which note the table has earned, or "" for none.
static func kind_for(state: Dictionary) -> String:
	if state.is_empty() or bool(state.get("over", false)):
		return ""
	for build in state.get("builds", []):
		if int(build["owner"]) == 0:
			return "peg"
	return "open_hand" if not (state.get("log", []) as Array).is_empty() else ""


static func bank(kind: String) -> Array:
	var lines: Array = PEG if kind == "peg" else OPEN_HAND
	return lines.map(func(line: String) -> String: return I18n.t(line))


## For a build with a notification bridge: asks the shared scheduler for one note.
static func offer(scheduler: Scheduler, state: Dictionary, day: int) -> Dictionary:
	var kind := kind_for(state)
	if kind == "":
		return {"scheduled": false, "reason": "not_earned", "hour": -1, "text": ""}
	return scheduler.try_schedule(kind, kind, bank(kind), day)
