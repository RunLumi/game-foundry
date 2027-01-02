extends RefCounted
## Every phrase that depends on the state of the game. The English text is the key
## (tools/i18n_extract.py collects the literals); numbers and names go in through {marks},
## and no sentence is put together from parts. Sums ("5 + 3") are arithmetic, not language.

const I18n = preload("res://scripts/i18n.gd")
const Rules = preload("res://scripts/rules.gd")

# i18n:begin
const CARD_NAMES := [
	"Ace of clubs", "Two of clubs", "Three of clubs", "Four of clubs", "Five of clubs", "Six of clubs", "Seven of clubs",
	"Eight of clubs", "Nine of clubs", "Ten of clubs", "Jack of clubs", "Queen of clubs", "King of clubs",
	"Ace of diamonds", "Two of diamonds", "Three of diamonds", "Four of diamonds", "Five of diamonds", "Six of diamonds", "Seven of diamonds",
	"Eight of diamonds", "Nine of diamonds", "Ten of diamonds", "Jack of diamonds", "Queen of diamonds", "King of diamonds",
	"Ace of hearts", "Two of hearts", "Three of hearts", "Four of hearts", "Five of hearts", "Six of hearts", "Seven of hearts",
	"Eight of hearts", "Nine of hearts", "Ten of hearts", "Jack of hearts", "Queen of hearts", "King of hearts",
	"Ace of spades", "Two of spades", "Three of spades", "Four of spades", "Five of spades", "Six of spades", "Seven of spades",
	"Eight of spades", "Nine of spades", "Ten of spades", "Jack of spades", "Queen of spades", "King of spades",
]
const OPPONENTS := ["Nan", "Uncle Ray", "Great-aunt Dot"]
## The short names written on the computer's peg and cards.
const TAGS := ["Nan", "Ray", "Dot"]
const LEVELS := ["Gentle", "Careful", "Crafty"]
const FACE_TAKE := ["Take the jack", "Take the queen", "Take the king"]
## One fact for each reason scripts/hint.gd can give, worded to claim no more than it does.
const REASON_TEXT := {
	"only_move": "It is the only move the rules allow.",
	"sweep": "It takes everything off the table. A sweep is worth 1 point.",
	"big_casino": "It puts the ten of diamonds in your pile. It is worth 2 points.",
	"little_casino": "It puts the two of spades in your pile. It is worth 1 point.",
	"aces": "It puts an ace in your pile. Each ace is worth 1 point.",
	"spades": "It puts a spade in your pile. Most spades is worth 1 point.",
	"most_cards": "No other take adds more cards to your pile. Most cards is worth 3 points.",
	"take": "It takes cards off the table into your pile.",
	"build_for_later": "It pegs a build, and you hold the card that takes it.",
	"safe_trail": "This card is worth no points of its own, and no single card can now sweep the table or take a scoring card it could not take before.",
	"lay_down": "It lays one card on the table.",
}
# i18n:end

## Unicode "left-to-right isolate" and its end.
const LRI := "\u2066"
const PDI := "\u2069"


## A card's number as it is written on cards, buttons, pegs and the slip: the ace is A.
static func num(v: int) -> String:
	return "A" if v == 1 else str(v)


## Arithmetic reads left to right in every language: held apart from the words round it, or a
## right-to-left sentence would show "10 = 6 + 4" as "4 + 6 = 10".
static func held(sum: String) -> String:
	return LRI + sum + PDI


static func _with_sum(template: String, number: String, sum: String) -> String:
	var plain := template.format({"v": number, "sum": sum})
	var whole := "%s = %s" % [number, sum]
	if plain.contains(whole):
		return plain.replace(whole, held(whole))
	return template.format({"v": held(number), "sum": held(sum)})


static func card_name(card: int) -> String:
	return I18n.t(CARD_NAMES[card])


static func opponent(level: int) -> String:
	return I18n.t(OPPONENTS[clampi(level, 0, 2)])


static func tag(level: int) -> String:
	return I18n.t(TAGS[clampi(level, 0, 2)])


static func level_name(level: int) -> String:
	return I18n.t(LEVELS[clampi(level, 0, 2)])


static func reason(key: String) -> String:
	return I18n.t(REASON_TEXT[key]) if REASON_TEXT.has(key) else I18n.t(REASON_TEXT["take"])


static func build_of(state: Dictionary, id: int) -> Dictionary:
	for b in state.get("builds", []):
		if int(b["id"]) == id:
			return b
	return {}


## "5 + 3, 8": a comma between the groups (a dot would read as "times"). The plus signs are
## tied to their numbers, so a long sum wraps between groups.
static func sum_of(groups: Array) -> String:
	var out := PackedStringArray()
	for group in groups:
		var nums := PackedStringArray()
		for v in group:
			nums.append(num(v))
		out.append("\u00a0+\u00a0".join(nums))
	return ", ".join(out)


## The numbers a move adds up, group by group: what the button and the slip show.
static func value_groups(state: Dictionary, action: Dictionary) -> Array:
	var card := int(action["card"])
	var why: Dictionary = Rules.explain(state, action)
	var groups: Array = []
	for g in why.get("groups", []):
		groups.append((g as Array).map(func(c: int) -> int: return Rules.value(c)))
	if action["type"] == "capture":
		for id in action.get("builds", []):
			var b := build_of(state, int(id))
			if not b.is_empty():
				groups.append([int(b["value"])])
	elif action["type"] == "build" and int(action.get("onto", -1)) >= 0:
		var old := build_of(state, int(action["onto"]))
		if not old.is_empty() and int(old["value"]) != int(action["value"]) and not groups.is_empty():
			groups[0] = [int(old["value"]), Rules.value(card)]
	return groups


## What a button that plays `action` says.
static func action_label(state: Dictionary, action: Dictionary) -> String:
	var card := int(action["card"])
	match String(action["type"]):
		"trail":
			return I18n.t("Lay it down")
		"capture":
			if Rules.is_face(card):
				return I18n.t(FACE_TAKE[Rules.rank(card) - 10])
			return _with_sum(I18n.t("Take: {v} = {sum}"), num(Rules.value(card)), sum_of(value_groups(state, action)))
	var v := int(action["value"])
	var sum := sum_of(value_groups(state, action))
	var onto := int(action.get("onto", -1))
	if onto < 0:
		return _with_sum(I18n.t("Build {v}: {sum}"), num(v), sum)
	var old := build_of(state, onto)
	if not old.is_empty() and int(old["value"]) != v:
		return _with_sum(I18n.t("Raise to {v}: {sum}"), num(v), sum)
	return _with_sum(I18n.t("Add to {v}: {sum}"), num(v), sum)


## The short line over a move on the slip. `seat` 0 is the player.
static func move_line(move: Dictionary, level: int) -> String:
	var mine := int(move["seat"]) == 0
	var marks := {"name": opponent(level), "v": num(int(move.get("value", 0)))}
	if move.get("sweep", false):
		return I18n.t("You sweep the table") if mine else I18n.t("{name} sweeps the table").format(marks)
	match String(move["kind"]):
		"take", "face":
			return I18n.t("You take") if mine else I18n.t("{name} takes").format(marks)
		"build":
			return (I18n.t("You build {v}") if mine else I18n.t("{name} builds {v}")).format(marks)
		"raise":
			return (I18n.t("You raise to {v}") if mine else I18n.t("{name} raises to {v}")).format(marks)
		"add":
			return (I18n.t("You add to {v}") if mine else I18n.t("{name} adds to {v}")).format(marks)
	return I18n.t("You lay down") if mine else I18n.t("{name} lays down").format(marks)


## Why a selection does nothing, from a rules code. `card_value` is the played card's number,
## `wanted` the number of the build the refused move would have made, `raising` whether that
## move was raising a build.
static func why(code: String, card_value: int, wanted: int, raising: bool = false) -> String:
	match code:
		"face_one_only":
			return I18n.t("A picture card takes one card of its own rank.")
		"faces_cannot_build":
			return I18n.t("Picture cards never go into a build.")
		"sum":
			if card_value == 0:
				return I18n.t("A picture card takes one card of its own rank.")
			return I18n.t("Those cards do not add up to {v}.").format({"v": num(card_value)})
		"no_card_to_take_it":
			return I18n.t("You need a card worth {v} in your hand to take that later.").format({"v": num(wanted)})
		"keep_your_card":
			return I18n.t("Your build needs that card. Keep it to take the build.")
		"owner_cannot_trail":
			return I18n.t("You have a build on the table, so you cannot just lay a card down.")
		"build_exists":
			if raising:
				return I18n.t("There is already a build of {v}, so no other build can be raised to it.").format({"v": num(wanted)})
			return I18n.t("There is already a build of {v}. Add to it instead.").format({"v": num(wanted)})
		"over_ten":
			return I18n.t("A build cannot be more than 10.")
		"no_such_build":
			return I18n.t("That build cannot be changed that way.")
		"nothing_taken":
			return I18n.t("There is nothing there to take.")
		"":
			return ""
	return I18n.t("That move is not allowed.")
