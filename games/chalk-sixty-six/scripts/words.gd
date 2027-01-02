extends RefCounted
## Every sentence the table says, in one place, so that translators see them together and the
## text-budget test can count them. The keys are the English texts.
const I18n = preload("res://scripts/i18n.gd")

## The three computer players, by level. Names are names: they are not translated.
const OPPONENTS := ["Poldi", "Resi", "Franz"]

#i18n>
const TEMPERS := ["easy-going", "steady", "sharp"]
const YOU := "You"
const PROMPT_LEAD := "Your lead."
const PROMPT_FOLLOW := "Your card."
const MUST_BEAT := "You hold a higher card of that suit. You must beat it."
const MUST_FOLLOW := "You must follow suit."
const MUST_TRUMP := "You have none of that suit. You must trump."
const HINT_SHOWN := "A move is marked. The ? sheet says why."
const MARRIAGE_READY := "King and queen. Play the lifted card to show them."
const ASK_CLOSE := "Close the talon? Nobody draws again."
const ASK_CLAIM := "Call 66? A wrong call loses the hand."
const YES_CLOSE := "Close"
const YES_CLAIM := "Call 66"
const NOT_NOW := "Not now"
const TALON_EMPTY := "The talon is used up. Follow suit from now on."
## Lines with %s take the computer player's name.
const EVENT := {
	"show_me_20": "You show 20.",
	"show_me_40": "You show 40.",
	"show_them_20": "%s shows 20.",
	"show_them_40": "%s shows 40.",
	"swap_me": "You take the trump card for your jack.",
	"swap_them": "%s takes the trump card for the jack.",
	"close_me": "You close the talon.",
	"close_them": "%s closes the talon.",
	"trick_me": "Your trick.",
	"trick_them": "%s takes the trick.",
	"claim_me": "You call 66.",
	"claim_them": "%s calls 66.",
	"leads_them": "%s leads: %s.",
	"plays_them": "%s plays: %s.",
}
## The player's own card from the pack, by name (%s). The other side's draw is never named.
const DRAW_ME := "You draw: %s."
## The fingerprint of the shuffled pack (%s), shown before the first card of a hand.
const SEALED := "Pack sealed: %s."
## The first-hand coach: each line goes away when the player has done what it says.
const COACH := [
	"Tap a card to lift it. Tap it again to play it.",
	"The card under the pack shows trumps. A trump beats every other suit.",
	"First to 66 points wins the hand. The slate counts down from 7.",
]
#<i18n


static func opponent(level: int) -> String:
	return OPPONENTS[clampi(level, 0, 2)]


## A line that names the computer player and a card.
static func event_card(key: String, level: int, card_name: String) -> String:
	return I18n.t(EVENT[key]) % [opponent(level), card_name]


static func event(key: String, level: int) -> String:
	var line := I18n.t(EVENT[key])
	return line % opponent(level) if line.contains("%s") else line
