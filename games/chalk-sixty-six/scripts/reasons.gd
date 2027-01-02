extends RefCounted
## "Why?" for the last hint: one sentence for each reason the engine's hint can give
## (scripts/hint.gd; the keys and what each one means are in docs/RULES-NOTES.md). The engine
## proves the fact; this file only words it. Marks in braces are filled from the hint's numbers:
## {card} and {jack} become card names, {suit} a suit name, the others stay numbers.
const I18n = preload("res://scripts/i18n.gd")
const CardView = preload("res://scripts/card.gd")

#i18n>
const SUITS := ["hearts", "diamonds", "spades", "clubs"]
## The sentences are the engine's own master sentences (docs/RULES-NOTES.md, Hint reasons). Two
## are reworded so that a card's name never stands in the middle of a sentence, where other
## languages would have to bend it: "exchange" and "sure_trick". A sentence about a card that
## does not name it gets the name put in front ("Ace of hearts. Your highest trump.").
const TEXT := {
	"claim_66": "You have {points} points. That is enough: go out.",
	"exchange": "Swap your trump jack for the card that lies face up: {card}.",
	"close": "You have {points} points and need {need} more. Closing stops the drawing; from then on they must follow suit.",
	"marriage_out": "King and queen of {suit}: {value} points bring you to {total}. That is enough to go out.",
	"marriage_waits": "Show king and queen of {suit} for {value} points. They count as soon as you win a trick.",
	"marriage": "Show king and queen of {suit}: {value} points bring you to {total}.",
	"only_card": "This is the only card you may play.",
	"exact_win": "Every card is known now. Played right from here, this card wins the hand with at least {game_points} game points, whatever they play.",
	"exact_win_1": "Every card is known now. Played right from here, this card wins the hand with at least 1 game point, whatever they play.",
	"exact_least_loss": "Every card is known now. The hand cannot be won; no card loses less than this one ({game_points} game points).",
	"exact_least_loss_1": "Every card is known now. The hand cannot be won; no card loses less than this one (1 game point).",
	"takes_and_out": "This takes the trick and brings you to {total}: enough to go out.",
	"sure_trick": "{card}: they cannot hold a card that beats it.",
	"cheapest_winner": "Your lowest card that takes this trick. The trick is worth {points}.",
	"takes_trick": "This takes the trick, worth {points}.",
	"cannot_win_lowest": "You cannot take this trick. This card gives away the fewest points.",
	"keeps_marriage": "This keeps your king and queen of {suit} together.",
	"highest_trump": "Your highest trump.",
	"lowest_card": "None of the cards you may play is worth less.",
	"only_of_suit": "Your only card of {suit}.",
	"highest_of_suit": "Your highest card of {suit}.",
	"keeps_higher": "You keep a higher card of {suit} back.",
}
## Reasons that have their own sentence when the number in them is 1.
const SINGULAR := {"exact_win": "game_points", "exact_least_loss": "game_points"}
#<i18n


## A kept hint read back from a file is used only if it is what `keep` writes: a known reason and
## whole numbers for its marks. Anything else is treated as no hint.
static func sound(kept: Dictionary) -> bool:
	var key: Variant = kept.get("key")
	var args: Variant = kept.get("args")
	if typeof(key) != TYPE_STRING or not TEXT.has(key) or (key as String).ends_with("_1") or typeof(args) != TYPE_DICTIONARY:
		return false
	for name: Variant in args:
		if typeof(name) != TYPE_STRING or typeof(args[name]) != TYPE_INT:
			return false
	return true


## What is kept of a hint for the "?" sheet (and saved): plain data.
static func keep(hint: Dictionary) -> Dictionary:
	var args: Variant = hint.get("reason_args", {})
	return {"key": str(hint.get("reason_key", "")), "args": (args as Dictionary).duplicate() if typeof(args) == TYPE_DICTIONARY else {}}


static func sentence(kept: Dictionary) -> String:
	if not sound(kept):
		return ""
	var key := str(kept.get("key", ""))
	var args: Variant = kept.get("args", {})
	var source: String = TEXT[key]
	if SINGULAR.has(key) and int((args as Dictionary).get(SINGULAR[key], 0)) == 1:
		source = TEXT[key + "_1"]
	var text := I18n.t(source)
	var names_card := source.contains("{card}")
	for name: String in args:
		var value := int(args[name])
		var word := str(value)
		if name in ["card", "jack"] and value >= 0 and value < 20:
			word = CardView.name_of(value)
		elif name == "suit" and value >= 0 and value < 4:
			word = I18n.t(SUITS[value])
		text = text.replace("{%s}" % name, word)
	if text.contains("{"):
		return ""
	if (args as Dictionary).has("card") and not names_card:
		var card := int(args["card"])
		if card >= 0 and card < 20:
			text = "%s. %s" % [CardView.name_of(card), text]
	return text


## The cards a reason talks about, to draw beside it.
static func cards_of(kept: Dictionary) -> Array:
	var out: Array = []
	var args: Variant = kept.get("args", {})
	if not sound(kept):
		return out
	for name in ["card", "jack"]:
		if (args as Dictionary).has(name) and int(args[name]) >= 0 and int(args[name]) < 20:
			out.append(int(args[name]))
	return out
