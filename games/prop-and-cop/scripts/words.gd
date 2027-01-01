extends RefCounted
## Every sentence the play screen says, as complete English sentences for I18n.t. Host is main.gd.

const I18n = preload("res://scripts/i18n.gd")
const Hand = preload("res://scripts/hand.gd")
const Brain = preload("res://scripts/brain.gd")

const NAMES := {"winnie": "Winnie", "arthur": "Arthur", "ted": "Ted"}
const WHO := ["winnie", "arthur", "ted"]  # seats 1, 2 and 3
const BIDS := ["Pass", "Prop", "Cop", "Solo", "Misère", "Abundance", "Abundance in trumps", "Open misère", "All thirteen"]
## Clubs, diamonds, hearts, spades. Whole sentences, because languages bend the names of suits.
const SUITS := ["Clubs", "Diamonds", "Hearts", "Spades"]
const TURNED := ["Clubs are turned up. What is your hand worth?", "Diamonds are turned up. What is your hand worth?", "Hearts are turned up. What is your hand worth?", "Spades are turned up. What is your hand worth?"]
const TRUMPS := ["Clubs are trumps.", "Diamonds are trumps.", "Hearts are trumps.", "Spades are trumps."]
const FOLLOW := ["Clubs were led, and you have one.", "Diamonds were led, and you have one.", "Hearts were led, and you have one.", "Spades were led, and you have one."]
const COACH_BID := "Count your sure tricks. Five on your own make a solo."
const COACH_PLAY := ["Win five tricks. Follow the suit that is led, if you can.", "The highest card wins, but any trump beats the other suits."]
const COURT := {9: "Jack", 10: "Queen", 11: "King", 12: "Ace"}


static func name_of(seat: int) -> String:
	return I18n.t("You") if seat == 0 else NAMES[WHO[seat - 1]]


static func bid(b: int) -> String:
	return I18n.t(BIDS[b])


static func card(c: int) -> String:
	var r := c % 13
	return "%s, %s" % [I18n.t(SUITS[c / 13]), I18n.t(COURT[r]) if COURT.has(r) else str(r + 2)]


static func sentence(h) -> String:
	var g = h.game
	if h.said != "":
		return _hint(h)
	if h.refused:
		return I18n.t(FOLLOW[Hand.suit(g.trick()[0][1])])
	match g.phase:
		"bid":
			return _bidding(h)
		"suit":
			return I18n.t("Which suit shall be trumps?") if g.turn == 0 else I18n.t("%s is thinking.") % name_of(g.turn)
		"over":
			return _over(g)
	if h.peek:
		return I18n.t("This was the last trick.")
	if g.turn != 0:
		if g.trick().is_empty() and not g.plays.is_empty():
			return _took(g)
		return I18n.t("%s is thinking.") % name_of(g.turn)
	var mine: int = g.plays.filter(func(p: Array) -> bool: return p[0] == 0).size()
	if h.is_first_hand() and mine < COACH_PLAY.size() and g.contract == Hand.SOLO and g.declarer == 0:
		return I18n.t(COACH_PLAY[mine])
	if g.trick().is_empty():
		return (I18n.t("There are no trumps.") if g.trumps < 0 else I18n.t(TRUMPS[g.trumps])) + " " + I18n.t("You lead.")
	return I18n.t("%s leads. Your card.") % name_of(g.trick()[0][0])


static func _took(g) -> String:
	var w: int = Hand.winner_of(g.last_trick(), g.trumps)[0]
	return I18n.t("You take the trick.") if w == 0 else I18n.t("%s takes the trick.") % name_of(w)


static func _bidding(h) -> String:
	var g = h.game
	if g.turn != 0:
		return I18n.t("%s is thinking.") % name_of(g.turn)
	if g.is_left_alone():
		return I18n.t("Nobody accepts. Go higher, or throw the cards in.")
	var top: Array = g.top()
	if top[1] == Hand.PASS:
		return I18n.t(COACH_BID) if h.is_first_hand() else I18n.t(TURNED[Hand.suit(g.turned)])
	if top[1] == Hand.PROP:
		return I18n.t("%s proposes. Will you be the partner?") % name_of(top[0])
	return I18n.t("%s says: %s.") % [name_of(top[0]), bid(top[1])]


static func _over(g) -> String:
	if g.is_thrown_in():
		return I18n.t("Nobody plays. The cards are dealt again.")
	var what := bid(Hand.PROP if g.contract == Hand.COP else g.contract)
	var good: bool = g.decided() == 1
	if g.is_misere():
		return (I18n.t("%s: made, without a single trick.") if good else I18n.t("%s: lost, with a trick after all.")) % what
	return (I18n.t("%s: made, with %d of %d tricks.") if good else I18n.t("%s: lost, with %d of %d tricks.")) % [what, g.made(), Hand.NEEDS[g.contract]]


static func _hint(h) -> String:
	var part: PackedStringArray = h.said.split(" ")
	match part[0]:
		"bid":
			return I18n.t("%s: made in %d of %d imagined deals.") % [bid(int(part[1])), int(part[2]), int(part[3])]
		"pass":
			return I18n.t("Pass. Nothing here would be made often enough.")
		"throw":
			return I18n.t("Throw in. Nothing higher would be made often enough.")
		"suit":
			return I18n.t("This suit did best in the imagined deals.")
		"only":
			return I18n.t("Only this card is allowed.")
		"top":
			return I18n.t("Nobody can beat this card.")
		"cheap":
			return I18n.t("The lowest card that takes this trick.")
		"side":
			return I18n.t("Your side has this trick so far. Keep your high cards.")
		"same":
			return I18n.t("It makes no difference here. Take this one.")
		"under":
			return I18n.t("The highest card that stays under.")
		"lost":
			return I18n.t("You cannot win this trick. Give this one away.")
	return I18n.t("In %d deals that fit, no sensible card did better.") % int(part[1])


## Why the advised card: only what can be checked from what the player has seen. See tests/test_words.gd.
static func reason(g, c: int, tries: int, all_one: bool = false) -> String:
	var legal: Array = g.legal(0)
	var tried := "same" if all_one else "tried %d" % tries
	if legal.size() == 1:
		return "only"
	var on: Array = g.trick()
	var loses: bool = g.is_misere() and g.declarer == 0
	if on.is_empty():
		return "top" if not g.is_misere() and is_sure(g, c) else tried
	var best: Array = Hand.winner_of(on, g.trumps)
	var wins: bool = Hand.beats(c, best[1], g.trumps)
	if loses:
		var under := legal.filter(func(x: int) -> bool: return Hand.suit(x) == Hand.suit(on[0][1]) and not Hand.beats(x, best[1], g.trumps))
		return "under" if not wins and not under.is_empty() and c == under.max() else tried
	if g.is_misere():
		return tried
	if wins:
		if on.size() == 3:
			var cheaper := legal.filter(func(x: int) -> bool: return Hand.beats(x, best[1], g.trumps) and x < c and Hand.suit(x) == Hand.suit(c))
			return "cheap" if cheaper.is_empty() else "top"
		return "top" if is_sure(g, c) else tried
	if g.same_side(0, best[0]):
		return "side" if _is_lowest_given(legal, c, best[1], g.trumps) else tried
	if legal.all(func(x: int) -> bool: return not Hand.beats(x, best[1], g.trumps)):
		return "lost" if _is_lowest_given(legal, c, best[1], g.trumps) else tried
	return tried


## The lowest of its suit among the cards that do not take the trick.
static func _is_lowest_given(legal: Array, c: int, best: int, trumps: int) -> bool:
	return not legal.any(func(x: int) -> bool: return x < c and Hand.suit(x) == Hand.suit(c) and not Hand.beats(x, best, trumps))


## True when no card that the player has not seen can beat c in this trick.
static func is_sure(g, c: int) -> bool:
	var seen: Array = g.hand(0) + g.plays.map(func(p: Array) -> int: return p[1])
	for s in range(1, 4):
		if g.is_shown(s):
			seen += g.hand(s)
	var on: Array = g.trick()
	if not on.is_empty() and not Hand.beats(c, Hand.winner_of(on, g.trumps)[1], g.trumps):
		return false
	for x in 52:
		if not x in seen and Hand.beats(x, c, g.trumps):
			return false
	return true


## The main button.
static func action(h) -> String:
	var g = h.game
	match g.phase:
		"over":
			if h.is_journey_over():
				return I18n.t("Result")
			return I18n.t("Deal again") if g.is_thrown_in() else I18n.t("Next hand")
		"bid":
			return I18n.t("Throw in") if g.turn == 0 and g.is_left_alone() else I18n.t("Pass")
		"suit":
			return bid(Hand.ABUNDANCE)
	if h.advised >= 0:
		return I18n.t("Play it")
	return progress(g)


static func progress(g) -> String:
	var what := bid(Hand.PROP if g.contract == Hand.COP else g.contract)
	return "%s: %d" % [what, g.made()] if g.is_misere() else "%s: %d/%d" % [what, g.made(), Hand.NEEDS[g.contract]]


## The second line of a name plate: the last bid, the tricks, or what the hand brought.
static func plate(h, seat: int) -> String:
	var g = h.game
	if g.phase == "over":
		if g.is_thrown_in():
			return bid(0)
		var n: int = g.score()[seat]
		return signed(n)
	if g.phase == "play":
		return str(g.tricks()[seat])
	for i in range(g.bids.size() - 1, -1, -1):
		if g.bids[i][0] == seat:
			return short_bid(g.bids[i][1])
	return "–"


## A plate is narrow: the long names of bids become their number of tricks, as on the ticket.
static func short_bid(b: int) -> String:
	return bid(b) if b <= Hand.MISERE else str(Hand.NEEDS[b])


static func signed(n: int) -> String:
	return "+%d" % n if n > 0 else "−%d" % -n if n < 0 else "0"


## The table in words, for screen readers.
static func table(h) -> String:
	var g = h.game
	var out: PackedStringArray = []
	if g.phase == "bid":
		out.append(I18n.t("Turned up") + ": " + card(g.turned))
	elif g.phase != "suit" and not g.is_thrown_in():
		out.append("%s, %s" % [progress(g), name_of(g.declarer) + ("" if g.partner < 0 else ", " + name_of(g.partner))])
		out.append(I18n.t("There are no trumps.") if g.trumps < 0 else I18n.t(TRUMPS[g.trumps]))
	out.append(I18n.t("Dealer") + ": " + name_of(g.dealer))
	for s in [1, 2, 3, 0]:
		var line := "%s: %s" % [name_of(s), plate(h, s)]
		for p in h.shown_trick():
			if p[0] == s:
				line += ", " + card(p[1])
		out.append(line)
	for s in range(1, 4):
		if g.is_shown(s):
			out.append("%s: %s" % [name_of(s), "; ".join(g.hand(s).map(func(c: int) -> String: return card(c)))])
	return ". ".join(out)
