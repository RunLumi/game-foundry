extends RefCounted
## Every sentence the play screen says, as complete English sentences for I18n.t. Host is main.gd.

const I18n = preload("res://scripts/i18n.gd")
const Combo = preload("res://scripts/combo.gd")
const Brain = preload("res://scripts/brain.gd")

const NAMES := ["", "Mei", "Bo", "Rosa"]  # seats 1, 2 and 3
## Clubs, diamonds, hearts, spades.
const SUITS := ["Clubs", "Diamonds", "Hearts", "Spades"]
const COURT := {9: "Jack", 10: "Queen", 11: "King", 12: "Ace"}
const KINDS := ["", "Single", "Pair", "Three of a kind", "Straight", "Flush", "Full house", "Four of a kind", "Straight flush"]
const BEAT := {1: "Beat %s's single, or pass.", 2: "Beat %s's pair, or pass.", 3: "Beat %s's three of a kind, or pass.", 5: "Beat %s's five cards, or pass."}
const SIZE := {1: "Only a single card can answer.", 2: "Only a pair can answer.", 3: "Only three of a kind can answer.", 5: "Only five cards can answer."}
const BEGIN := {"hk": "You hold the three of diamonds, so you begin with it.", "manila": "You hold the three of clubs, so you begin with it."}
const FIRST := {"hk": "The first play must include the three of diamonds.", "manila": "The first play must include the three of clubs."}


static func name_of(seat: int) -> String:
	return I18n.t("You") if seat == 0 else NAMES[seat]


static func card(face: int) -> String:
	var r := face % 13
	return "%s, %s" % [I18n.t(SUITS[face / 13]), I18n.t(COURT[r]) if COURT.has(r) else str(r + 2)]


static func kind(cards: Array, rules: String) -> String:
	var r := Combo.read(cards, rules)
	return "" if r.is_empty() else I18n.t(KINDS[r[0]])


static func sentence(h) -> String:
	var g = h.game
	if g.is_over():
		return I18n.t("You are out first.") if g.winner == 0 else I18n.t("%s is out first. Cards you still hold: %d.") % [name_of(g.winner), g.hand(0).size()]
	if g.turn != 0:
		return I18n.t("%s is thinking.") % name_of(g.turn)
	if h.said != "":
		return _hint(h)
	if h.way >= 0:
		return I18n.t("%d of %d: %s.") % [h.way + 1, h.ways.size(), kind(h.picked, g.rules)]
	if not h.picked.is_empty():
		return _picked(h)
	if g.is_first():
		return I18n.t(BEGIN[g.rules])
	if g.top.is_empty():
		return I18n.t("Nobody goes higher. You lead.")
	if h.ways.is_empty():
		return I18n.t("Nothing you hold beats this. Pass.")
	if h.is_first_hand() and g.plays.size() < 8:
		return I18n.t("Higher cards win, and a two is the highest. Or pass.")
	return I18n.t(BEAT[g.top[1]]) % name_of(g.top_seat)


static func _picked(h) -> String:
	var g = h.game
	match g.refusal(h.picked):
		"":
			return I18n.t("%s. This can be played.") % kind(h.picked, g.rules)
		"first":
			return I18n.t(FIRST[g.rules])
		"size":
			return I18n.t(SIZE[g.top[1]])
		"low":
			return I18n.t("%s, but not high enough.") % kind(h.picked, g.rules)
	return I18n.t("These cards are not a play yet.")


static func _hint(h) -> String:
	var part: PackedStringArray = h.said.split(" ")
	match part[0]:
		"out":
			return I18n.t("These are your last cards. Out you go.")
		"free":
			return I18n.t("Nobody can beat this.")
		"bell":
			return I18n.t("Somebody has one card left. Lead more than one.")
		"high":
			return I18n.t("Somebody has one card left. Play your highest.")
		"five":
			return I18n.t("It gets rid of five cards at once.")
		"cheap":
			return I18n.t("The lowest play that is enough.")
		"low":
			return I18n.t("Your lowest card goes while you have the lead.")
		"pass":
			return I18n.t("Passing did better on average in %d imagined deals.") % int(part[1])
		"nothing":
			return I18n.t("Nothing you hold beats this. Pass.")
	return I18n.t("Best on average in %d imagined deals. Out first in %d.") % [int(part[1]), int(part[2])]


## Why the advised play: only what can be checked from what the player has seen. See tests/test_words.gd.
static func reason(g, cards: Array, tries: int, share: float) -> String:
	if cards.is_empty():
		return "nothing" if g.options().is_empty() else "pass %d" % tries
	var hand: Array = g.hand(0)
	if cards.size() == hand.size():
		return "out"
	var r := Combo.read(cards, g.rules)
	var counts := [g.hand(1).size(), g.hand(2).size(), g.hand(3).size()]
	if not Combo.can_be_beaten(r, Brain.unseen_by(Brain.look(g, 0)), counts.max(), g.rules):
		return "free"
	if counts.min() == 1:
		if g.top.is_empty() and r[1] > 1:
			return "bell"
		if r[1] == 1 and cards[0] == hand[-1]:
			return "high"
	if g.top.is_empty():
		if r[1] == 5:
			return "five"
		if cards == [hand[0]]:
			return "low"
	elif cards == g.options()[0]:
		return "cheap"
	return "tried %d %d" % [tries, roundi(share * tries)]


## The main button.
static func action(h) -> String:
	var g = h.game
	if g.is_over():
		return I18n.t("Count up")
	if h.picked.is_empty() and g.turn == 0 and g.can_pass():
		return I18n.t("Pass")
	return I18n.t("Play")


## What stands on a neighbour's door under the name. The frame says whose turn it is, and the flag who is out.
static func door(h, seat: int) -> String:
	return I18n.t("Pass") if h.game.has_passed(seat) and not h.game.is_over() else ""


## The whole house and the doors for a screen reader.
static func table(h) -> String:
	var g = h.game
	var out: PackedStringArray = []
	for p in g.storeys():
		out.append("%s: %s" % [name_of(p[0]), " + ".join(PackedStringArray(p[1].map(func(c: int) -> String: return card(Combo.face(c, g.rules)))))])
	return ". ".join(out)


static func doors(h) -> String:
	var g = h.game
	var out: PackedStringArray = []
	for s in range(1, 4):
		var does: String = I18n.t("%s is thinking.") % name_of(s) if g.turn == s and not g.is_over() else door(h, s)
		out.append("%s: %s %s" % [name_of(s), I18n.t("Cards: %d") % g.hand(s).size(), does])
	return ". ".join(out)
