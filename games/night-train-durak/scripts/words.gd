extends RefCounted
## Everything the game says about cards and moves, in the conductor's voice: dry, brief, kind.
const I18n = preload("res://scripts/i18n.gd")
const Rules = preload("res://scripts/rules.gd")

#i18n>
const RANK_NAMES := ["6", "7", "8", "9", "10", "Jack", "Queen", "King", "Ace"]
const SUIT_NAMES := ["clubs", "diamonds", "hearts", "spades"]
const SUIT_TRUMP := ["Clubs are trump.", "Diamonds are trump.", "Hearts are trump.", "Spades are trump."]
## The hint's sentence for each reason key of ai.gd.
const WHY := {
	"why_lowest_beats": "Lowest card that beats it.",
	"why_none_higher": "Nobody has a higher card of that suit left.",
	"why_cheapest_rank": "The cheapest card of a rank on the table.",
	"why_keep_trumps": "Keeps your trumps for later.",
	"why_take_cheap": "Taking is cheaper than spending a high trump.",
	"why_must_take": "Nothing in your hand beats it.",
	"why_pass_nothing_fits": "No card of a rank on the table.",
	"why_pass_keep": "Better to keep what you hold.",
	"why_transfer": "Same rank: pass the attack on.",
	"why_low_lead": "Your lowest card that is not a trump.",
	"why_low_trump": "Your lowest trump.",
	"why_pair": "You hold another card of that rank.",
	"why_cannot_beat": "The defender cannot beat it.",
	"why_take_not_all": "You cannot beat every card.",
	"why_sharp": "What a sharp player would do here.",
}
const COACH := [
	"You attack. Play a low card.",
	"They attack. Beat it with a higher card of the suit, or a trump.",
	"Nothing more to add? Sweep the table.",
]
const LEVELS := ["Gentle", "Steady", "Sharp"]
#<i18n
const BERTHS := [0, 12, 7, 23]


static func suit(s: int) -> String:
	return I18n.t(SUIT_NAMES[clampi(s, 0, 3)])


static func card_name(card: int) -> String:
	if card < 0 or card > 35:
		return I18n.t("Card")
	return I18n.t("%s of %s") % [I18n.t(RANK_NAMES[card % 9]), suit(card / 9)]


static func berth(seat: int) -> int:
	return BERTHS[clampi(seat, 0, 3)]


static func why(hint: Dictionary) -> String:
	return I18n.t(WHY.get(str(hint.get("why", "")), WHY["why_sharp"]))


## What just happened, for the status line: `move` by `seat` turned state `a` into `b`.
static func note(a: Dictionary, b: Dictionary, seat: int, move: Dictionary) -> String:
	var swept: bool = not (a["table"] as Array).is_empty() and (b["table"] as Array).is_empty()
	if swept or b["phase"] == "over":
		# A bout that ends on a card, not on a pass: say why nobody was asked for more.
		var full := I18n.t("The table is full.") + " " if ended_full(a, move) else ""
		if bool(a["taking"]):
			var who: int = a["defender"]
			return full + (I18n.t("You pick up.") if who == 0 else I18n.t("Berth %d picks up.") % berth(who))
		return full + I18n.t("Beaten.")
	if seat == 0:
		return ""
	var n := berth(seat)
	match str(move.get("t", "")):
		"attack":
			return (I18n.t("Berth %d attacks.") if (a["table"] as Array).is_empty() else I18n.t("Berth %d adds a card.")) % n
		"defend":
			return I18n.t("Berth %d beats it.") % n
		"take":
			return I18n.t("Berth %d takes.") % n
		"transfer":
			return I18n.t("Berth %d passes it on.") % n
	return ""


## True when this card ended the bout because no more may be added: the limit of the bout is reached, or the
## defender has no card left to answer another.
static func ended_full(a: Dictionary, move: Dictionary) -> bool:
	var kind := str(move.get("t", ""))
	if kind != "attack" and kind != "defend":
		return false
	var table: Array = a["table"]
	var lying := table.size() + (1 if kind == "attack" else 0)
	var open := Rules.unbeaten(table) + (1 if kind == "attack" else -1)
	var held: int = (a["hands"][a["defender"]] as Array).size() - (1 if kind == "defend" else 0)
	return lying >= int(a["limit"]) or open >= held


## Why a card the player tapped cannot be played now: one true sentence.
static func refusal(s: Dictionary, card: int) -> String:
	if s["phase"] != "defend":
		return I18n.t("Only a rank that is on the table.")
	var table: Array = s["table"]
	var beats := false
	var same_rank := false
	for pair: Array in table:
		same_rank = same_rank or Rules.rank_of(card) == Rules.rank_of(pair[0])
		beats = beats or (int(pair[1]) < 0 and Rules.beats(card, pair[0], s["trump"]))
	# A card of the attack's rank is a card to pass the attack on with: say that this is what cannot be done.
	if same_rank and not beats and bool(s["opts"]["transfer"]):
		return I18n.t("This attack cannot be passed on.")
	return I18n.t("That card does not beat it.")


## What the player may do now; "" while the others play.
static func prompt(s: Dictionary) -> String:
	if s["phase"] == "over" or int(s["turn"]) != 0:
		return ""
	match str(s["phase"]):
		"attack":
			return I18n.t("Your lead.")
		"defend":
			return I18n.t("Beat it, or take.")
	if bool(s["taking"]):
		return I18n.t("They take. Add a card, or pass.")
	return I18n.t("Add a card, or call it beaten.")


static func ending(s: Dictionary) -> String:
	var fool: int = s["fool"]
	if fool == -2:
		return I18n.t("Nobody is the fool. A draw.")
	if fool == 0:
		return I18n.t("You are the fool. Tea is on you.")
	return I18n.t("Berth %d is the fool.") % berth(fool)
