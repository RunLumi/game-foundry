extends RefCounted
## Return nudges (DESIGN.md, Return nudges). Two kinds, each from real state: a hand left open
## (the line names the trump suit of that very hand) and the route (the line names the station
## the player is really at). The caps, quiet hours, back-off and rotation live in the vendored
## foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
##
## NOT SENT BY THIS BUILD: nothing is asked or scheduled until a build carries the native
## LocalNotifications bridge, and this one does not. The lines were written by the agent that
## built the game and have NOT been read by a person; AGENTS.md asks for that before any of
## them may be sent.
const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const I18n = preload("res://scripts/i18n.gd")
const Words = preload("res://scripts/words.gd")

const OPEN := "open_hand"
const STATION := "next_station"

#i18n>
## {suit} is the trump suit of the hand on the table, in small letters.
const OPEN_HAND := [
	"Your cards are still on the little table. Trump is {suit}.",
	"The hand is where you left it. Nobody has touched the deck. Trump: {suit}.",
	"The glasses are where they stood. So are your cards. Trump is still {suit}.",
	"The tea went cold. The trump did not change: {suit}.",
	"I walked past your compartment. Cards face down, {suit} for trump, everything in order.",
	"A hand is waiting under the window. Trump is {suit}, as you will remember.",
	"Nobody has peeked. I checked. Trump is {suit}.",
	"The table is folded down and the cards are on it. The trump card says {suit}.",
	"Your hand is keeping its place. So is the deck, with {suit} showing underneath.",
	"It is your move in the compartment. Trump is {suit}. No one is counting the minutes.",
	"The bout is half played. The trump, {suit}, is fully decided.",
	"The deck has not been shuffled since. It is the same hand, and trump is {suit}.",
	"The lamp over your table is on, and the trump under the deck is {suit}.",
	"Your cards have not moved. The country outside has, a little. Trump is {suit}.",
	"I have punched nothing since you left. The hand is open and the trump is {suit}.",
	"There is a hand on the table with your name on it, so to speak. Trump is {suit}.",
	"The table is small, but it has kept your whole hand. Trump is {suit}.",
	"One hand, unfinished, by the window. Trump is {suit}. The samovar is hot if you want it.",
	"Your seat is warm and your cards are cold. Trump remains {suit}.",
	"The deck is lying across a card of {suit}. It has been lying there a while.",
	"No one has been made the fool yet. The hand is open, and {suit} is trump.",
	"When you are ready: the same cards, the same table, {suit} for trump.",
]
## {n} is the number of stations the player has reached.
const NEXT_STATION := [
	"The samovar is hot again. Station {n} is behind you.",
	"Station {n} is behind us. The next lamp is not lit yet.",
	"We are standing just past station {n}. The cards are shuffled.",
	"Your ticket is punched as far as station {n}. There is room for more holes.",
	"The line goes on after station {n}. So does the deck.",
	"Thirty-six cards, one table, and station {n} already on your ticket.",
	"I have a fresh deck and a clean glass. Your ticket says station {n}.",
	"Past station {n} the country gets flatter. Good weather for cards.",
	"The next hand is dealt when you sit down, not before. Station {n} so far.",
	"Nobody gets off at station {n}. The table is free.",
	"Six cards each, lowest trump leads. You know the rest. Station {n} is behind you.",
	"The lamp for station {n} is lit. The one after it is waiting for a hand.",
	"A night train is a long thing. You are at station {n} of it.",
	"There is a six at the bottom of every good story. Station {n} is where yours paused.",
	"The window shows nothing but telegraph poles. The table shows more. Station {n}.",
	"I counted the deck. Thirty-six. Station {n} is behind you and the tea is strong.",
	"Between station {n} and the next one there is time for exactly one hand.",
	"Your compartment is quiet. Station {n} went by some time ago.",
	"The trump has not been turned yet. Station {n} is where we stand.",
	"The glass holders have been polished. Otherwise all is as you left it at station {n}.",
	"After station {n} the timetable is blank. It usually is, at night.",
	"Your berth is made up and the deck is squared. Station {n} on the ticket.",
]
#<i18n

var scheduler := Scheduler.new()
## Tests set this: the native bridge is not in a headless run.
var force_available := false


func available() -> bool:
	return force_available or Engine.has_singleton("LocalNotifications")


## Which nudge the saved game has earned; {} when there is nothing real to say.
static func earned(game: Dictionary, stats: Dictionary) -> Dictionary:
	if not game.is_empty() and str(game.get("phase", "over")) != "over" and _begun(game):
		return {"type": OPEN, "bank": _filled(OPEN_HAND, "{suit}", Words.suit(int(game["trump"])))}
	if int(stats.get("hands", 0)) > 0:
		return {"type": STATION, "bank": _filled(NEXT_STATION, "{n}", str(int(stats.get("stations", 0))))}
	return {}


## A hand counts as left open once a card has been played in it.
static func _begun(game: Dictionary) -> bool:
	return int(game.get("bout", 0)) > 0 or not (game.get("table", []) as Array).is_empty()


static func _filled(bank: Array, mark: String, value: String) -> Array:
	var out: Array = []
	for line: String in bank:
		out.append(I18n.t(line).replace(mark, value))
	return out


func restore(saved: Dictionary) -> void:
	scheduler.consent_asked = bool(saved.get("asked", false))
	scheduler.consented = bool(saved.get("allowed", false))
	scheduler.set_type_enabled(OPEN, bool(saved.get("open", true)))
	scheduler.set_type_enabled(STATION, bool(saved.get("station", true)))
	scheduler.ignored_streak = int(saved.get("ignored", 0))
	scheduler.sent_days.clear()
	for d: Variant in saved.get("sent", []):
		scheduler.sent_days.append(int(d))
	scheduler.line_last_day = (saved.get("lines", {}) as Dictionary).duplicate()


func snapshot(into: Dictionary) -> void:
	into["asked"] = scheduler.consent_asked
	into["allowed"] = scheduler.consented
	into["open"] = scheduler.is_type_enabled(OPEN)
	into["station"] = scheduler.is_type_enabled(STATION)
	into["ignored"] = scheduler.ignored_streak
	into["sent"] = scheduler.sent_days.slice(-40)
	into["lines"] = scheduler.line_last_day.duplicate()


## Called when the player leaves: at most one note, and only if there is something true to say.
func offer(game: Dictionary, stats: Dictionary, day: int) -> Dictionary:
	if not available():
		return {"scheduled": false, "reason": "no_bridge", "hour": -1, "text": ""}
	var e := earned(game, stats)
	if e.is_empty():
		return {"scheduled": false, "reason": "not_earned", "hour": -1, "text": ""}
	return scheduler.try_schedule(e["type"], "table", e["bank"], day)
