extends RefCounted
## Return notes for a tray left half done.
##
## NOT SENT BY THIS BUILD. It has no local-notification bridge, asks for no permission, shows no
## reminder switch and schedules nothing; no screen reads this file. The lines are English only,
## were written by the agent that built the game and have NOT been read by a person yet.
## AGENTS.md asks for that, and for translation, before any of them is sent.
##
## The only thing that would earn a note is a saved tray with at least one tap that is not over.
## The lines carry no score and no count, invent nobody, and press for nothing.

const Rules = preload("res://scripts/rules.gd")

const LINES := [
	"Your tray is as you left it, jar and all.",
	"Some sea glass is still on the slate. It has all day.",
	"The jar is partly filled. It looks quite pleased with itself.",
	"There is a group in your tray that has been waiting politely.",
	"Nothing has moved. Sea glass is very good at that.",
	"The tide is out, and your tray has stayed exactly put.",
	"A few pieces are still looking for the jar.",
	"Your half-emptied tray kept your place.",
	"The glass that took years to get smooth can wait a while longer.",
	"One tray, part done, no clock on it.",
	"The last piece has not been picked up yet.",
	"Your slate still has some colour on it.",
	"That tray can still be picked up whenever you like.",
	"The columns are standing where you left them.",
	"Somewhere in your tray is a very satisfying tap.",
	"The jar lid is off. No rush.",
	"You left a tray mid-thought. It saved the thought.",
	"The beach has been quiet. Your tray has too.",
	"There is still glass to collect, when it suits you.",
	"Your tray is open at the same spot.",
]


## True when a saved tray is worth a note: begun and not over.
static func earned(state) -> bool:
	return state.has_tray() and not state.history.is_empty() and not state.over()


## Lines rotate: the one after `last` (-1 before the first).
static func next_line(last: int) -> int:
	return posmod(last + 1, LINES.size())
