extends SceneTree
## The rules (scripts/rules.gd): every sentence of DESIGN "Rules as built", the save check, what a seat may know,
## and 7,200 simulated hands (random moves and the computer players) checked after every single move.

const Rules = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")

const VIEW_KEYS := ["bout", "counts", "defender", "discard", "hand", "lead", "limit", "opts", "out", "passed", "phase",
	"players", "seat", "seen", "table", "taking", "talon_count", "trump", "trump_card", "turn"]
const SPADES := "As"

var checks := 0
var failures := 0
var longest := 0
var full_deck: Array = range(36)


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 40:
			print("FAIL: ", what)


## The same count for the simulation, where building a sentence for every check of every move would take minutes.
func sure(ok: bool, label: String, what: String, moves: int = -1, move: Dictionary = {}) -> void:
	checks += 1
	if not ok:
		expect(false, "%s: %s (move %d %s)" % [label, what, moves, move])
		checks -= 1


func _initialize() -> void:
	dealing()
	beginning()
	beating()
	throwing_in()
	limits()
	taking()
	transfer()
	drawing()
	going_out()
	epaulettes()
	saves()
	views()
	helpers()
	simulate(false)
	simulate(true)
	print("longest hand: %d moves" % longest)
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


# ---------------------------------------------------------------- helpers
## "10h" -> the ten of hearts.
func c(text: String) -> int:
	return "cdhs".find(text.right(1)) * 9 + Rules.RANKS.find(text.left(-1))

func cs(texts: Array) -> Array:
	var list: Array = []
	for text: String in texts:
		list.append(c(text))
	return list

func att(text: String) -> Dictionary:
	return {"t": "attack", "c": c(text)}

func beat(text: String, on: int) -> Dictionary:
	return {"t": "defend", "c": c(text), "on": on}

func has_move(s: Dictionary, move: Dictionary) -> bool:
	return Rules.is_legal(s, move)

## Plays a move that must be legal.
func go(s: Dictionary, move: Dictionary, what: String) -> Dictionary:
	expect(Rules.is_legal(s, move), "%s: %s is legal" % [what, move])
	return Rules.play(s, move)

## A position by hand: the given hands, the deck (its first card is the trump card; [] when the deck is gone, and
## then trump_text only names the suit), everything else in the discard pile. Not a real deal, so valid() is not
## asked about it.
func craft(hands: Array, trump_text: String, talon: Array = [], opts: Dictionary = {}, lead: int = 0, bout: int = 1) -> Dictionary:
	var used: Array = cs(talon)
	var held: Array = []
	var seen: Array = []
	for hand: Array in hands:
		held.append(cs(hand))
		used.append_array(cs(hand))
		seen.append([])
	var discard: Array = []
	for card in 36:
		if not used.has(card):
			discard.append(card)
	var s := {
		"v": 1, "seed": 0, "players": hands.size(), "opts": Rules.clean_opts(opts), "deck_order": range(36),
		"hands": held, "talon": cs(talon), "trump": Rules.suit_of(c(trump_text)), "trump_card": c(trump_text),
		"lead": 0, "defender": 1, "table": [], "discard": discard, "taking": false, "passed": [], "limit": 6,
		"bout": bout, "turn": 0, "phase": "attack", "out": [], "fool": -1, "epaulettes": false, "seen": seen,
		"last_bout": {},
	}
	Rules._begin(s, lead)
	return s

func all_cards(s: Dictionary) -> Array:
	var all: Array = (s["talon"] as Array) + (s["discard"] as Array)
	for hand: Array in s["hands"]:
		all.append_array(hand)
	for pair: Array in s["table"]:
		for card: int in pair:
			if card >= 0:
				all.append(card)
	all.sort()
	return all

func sorted(list: Array) -> Array:
	var copy := list.duplicate()
	copy.sort()
	return copy

# ---------------------------------------------------------------- deck and deal
func dealing() -> void:
	var decks := {}
	for n: int in [2, 3, 4]:
		for seed_value in 40:
			var s := Rules.new_hand(n, seed_value, {})
			var deck: Array = s["deck_order"]
			decks[str(deck)] = true
			expect(sorted(deck) == range(36), "36 cards, six to ace in four suits, each once")
			expect(Rules.valid(s), "a fresh hand is a valid save (%d players, seed %d)" % [n, seed_value])
			expect(s == Rules.new_hand(n, seed_value, {}), "a seed always deals the same")
			expect(all_cards(s) == range(36), "every card is somewhere")
			for seat in n:
				var hand: Array = s["hands"][seat]
				expect(hand.size() == 6, "six cards each")
				expect(hand[0] == deck[seat] and hand[5] == deck[5 * n + seat], "dealt one at a time round the table")
			expect(s["trump_card"] == deck[6 * n] and s["trump"] == Rules.suit_of(deck[6 * n]), "the next card is turned up: trump")
			var talon: Array = s["talon"]
			expect(talon.size() == 36 - 6 * n and talon[0] == s["trump_card"], "the trump card lies under the deck")
			expect(talon.back() == deck[6 * n + 1], "the card after the trump card is drawn first")
			expect(s["players"] == n and s["bout"] == 0 and s["discard"] == [] and s["table"] == [], "a clean table")
			expect(s["fool"] == -1 and s["phase"] == "attack" and s["out"] == [] and s["last_bout"] == {}, "nothing decided yet")
	expect(decks.size() == 40, "every seed shuffles differently, whatever the number of players (%d of 40)" % decks.size())
	var plain: Dictionary = Rules.new_hand(2, 1, {})["opts"]
	expect(plain == {"transfer": false, "neighbours_only": false, "first_five": true}, "the switches as the ticket starts")
	var set_opts: Dictionary = Rules.new_hand(2, 1, {"transfer": true, "neighbours_only": true, "first_five": false})["opts"]
	expect(set_opts == {"transfer": true, "neighbours_only": true, "first_five": false}, "the switches are kept")
	expect(Rules.new_hand(9, 1, {})["players"] == 4 and Rules.new_hand(0, 1, {})["players"] == 2, "two to four players")
	expect(Rules.RANKS == ["6", "7", "8", "9", "10", "J", "Q", "K", "A"], "the ranks")

# ---------------------------------------------------------------- who begins
func beginning() -> void:
	var without_trump := 0
	for n: int in [2, 3, 4]:
		for seed_value in 700:
			var s := Rules.new_hand(n, seed_value, {})
			var lowest := 99
			var holder := -1
			for seat in n:
				for card: int in s["hands"][seat]:
					if card / 9 == int(s["trump"]) and card % 9 < lowest:
						lowest = card % 9
						holder = seat
			if holder >= 0:
				expect(s["lead"] == holder, "whoever holds the lowest trump begins")
			else:
				without_trump += 1
				expect(s["lead"] == (seed_value % n + 1) % n, "nobody holds a trump: the player after the dealer")
				expect(Rules.dealer_of(n, seed_value) == seed_value % n, "the dealer comes from the seed")
			expect(s["defender"] == (int(s["lead"]) + 1) % n, "the defender is the next player clockwise")
			expect(s["turn"] == s["lead"] and s["phase"] == "attack", "the attacker leads")
			expect(s == Rules.new_hand(n, seed_value, {}, -1, -1), "after a draw the lowest trump begins again")
		for fool in n:
			var later := Rules.new_hand(n, 5, {}, -1, fool)
			expect(later["lead"] == (fool + n - 1) % n and later["defender"] == fool, "the player on the fool's right attacks the fool")
			expect(Rules.valid(later), "a later hand is a valid save")
			var named := Rules.new_hand(n, 5, {}, fool)
			expect(named["lead"] == fool and named["defender"] == (fool + 1) % n, "a named first attacker leads")
	expect(without_trump > 0, "a deal with no trump in any hand was seen (%d)" % without_trump)
	var s := Rules.new_hand(3, 4, {})
	var moves := Rules.legal(s)
	expect(moves.size() == 6, "the attacker may lead any of the six cards")
	for move: Dictionary in moves:
		expect(move["t"] == "attack" and (s["hands"][s["lead"]] as Array).has(move["c"]), "a lead is one card of the hand")
	var after := Rules.play(s, moves[2])
	expect(after["table"] == [[moves[2]["c"], -1]] and after["phase"] == "defend", "the attacker leads one card")
	expect(after["turn"] == after["defender"], "then the defender must answer")
	expect((after["hands"][s["lead"]] as Array).size() == 5 and s["table"] == [], "play() leaves the old state alone")

# ---------------------------------------------------------------- beating
func beating() -> void:
	for trump in 4:
		for card in 36:
			for other in 36:
				var same: bool = card / 9 == other / 9
				var want: bool = (same and card % 9 > other % 9) or (not same and card / 9 == trump)
				expect(Rules.beats(card, other, trump) == want, "beats(%d, %d, trump %d)" % [card, other, trump])
	var spades := 3
	expect(Rules.beats(c("7h"), c("6h"), spades), "a higher card of the suit beats")
	expect(not Rules.beats(c("6h"), c("7h"), spades) and not Rules.beats(c("7h"), c("7h"), spades), "a lower or equal card does not")
	expect(not Rules.beats(c("Ad"), c("6h"), spades), "another plain suit never beats")
	expect(Rules.beats(c("6s"), c("Ah"), spades), "any trump beats a plain card")
	expect(Rules.beats(c("7s"), c("6s"), spades) and not Rules.beats(c("6s"), c("7s"), spades), "a trump only falls to a higher trump")
	expect(not Rules.beats(c("Ah"), c("6s"), spades), "a plain ace does not beat the six of trumps")
	var s := craft([["6h", "9c"], ["7h", "5s".replace("5", "6"), "Ad", "8c"]], SPADES)
	s = go(s, att("6h"), "beating")
	var moves := Rules.legal(s)
	expect(moves.size() == 3 and has_move(s, beat("7h", 0)) and has_move(s, beat("6s", 0)), "higher heart or any trump, nothing else")
	expect(has_move(s, {"t": "take"}) and not has_move(s, beat("Ad", 0)) and not has_move(s, att("7h")), "the ace of diamonds cannot")

# ---------------------------------------------------------------- throwing in
func throwing_in() -> void:
	var s := craft([["6c", "8d", "Qh"], ["8c", "9d", "Kh", "Ah"], ["6d", "8h", "Jh"]], SPADES)
	expect(s["defender"] == 1 and s["limit"] == 4, "three players: seat 1 defends, four cards at most")
	s = go(s, att("6c"), "lead")
	expect(Rules.legal(s).size() == 2 and not has_move(s, att("8d")), "nobody adds while a card is unbeaten")
	s = go(s, beat("8c", 0), "beat")
	expect(s["phase"] == "offer" and s["turn"] == 0, "every card beaten: the leading attacker is asked first")
	expect(has_move(s, att("8d")) and not has_move(s, att("Qh")), "a rank on the table may be added (here from a defence card)")
	expect(has_move(s, {"t": "pass"}) and Rules.legal(s).size() == 2, "or nothing")
	s = go(s, {"t": "pass"}, "leader passes")
	expect(s["turn"] == 2 and s["passed"] == [0], "then the others clockwise from the defender's left")
	expect(has_move(s, att("6d")) and has_move(s, att("8h")) and not has_move(s, att("Jh")), "six and eight fit, the jack does not")
	s = go(s, att("6d"), "seat 2 throws in")
	expect(s["phase"] == "defend" and s["turn"] == 1 and s["table"].size() == 2, "the defender answers whoever threw in")
	s = go(s, beat("9d", 1), "beat the second")
	expect(s["turn"] == 0 and s["passed"] == [] and s["phase"] == "offer", "the round of offers begins again with the leader")
	s = go(s, {"t": "pass"}, "leader passes again")
	s = go(s, {"t": "pass"}, "seat 2 passes")
	expect(sorted(s["discard"]).has(c("6c")) and s["table"] == [], "nobody adds: the bout is swept to the discard pile")
	for text: String in ["6c", "8c", "6d", "9d"]:
		expect((s["discard"] as Array).has(c(text)), "%s is in the discard pile" % text)
	expect(s["lead"] == 1 and s["defender"] == 2 and s["turn"] == 1 and s["phase"] == "attack", "the defender attacks next")
	expect(s["last_bout"] == {"table": [[c("6c"), c("8c")], [c("6d"), c("9d")]], "taken": false, "defender": 1}, "the last bout is kept")
	expect(s["bout"] == 2, "the bouts are counted")
	four_at_the_table(false)
	four_at_the_table(true)


func four_at_the_table(neighbours_only: bool) -> void:
	var hands := [["6c", "7d", "Kc"], ["7c", "Kh", "Ah", "Qh"], ["6d", "Kd", "Jc"], ["6h", "7h", "Jd"]]
	var s := craft(hands, SPADES, [], {"neighbours_only": neighbours_only})
	var label := "only neighbours" if neighbours_only else "everybody"
	s = go(s, att("6c"), label)
	s = go(s, beat("7c", 0), label)
	expect(Rules.throwers(s) == ([0, 2] if neighbours_only else [0, 2, 3]), "%s: who may throw in, in order" % label)
	s = go(s, {"t": "pass"}, label)
	expect(s["turn"] == 2, "%s: the defender's left-hand neighbour is next" % label)
	s = go(s, {"t": "pass"}, label)
	if neighbours_only:
		expect(s["phase"] == "attack" and s["lead"] == 1, "only neighbours: the player opposite is never asked")
		return
	expect(s["turn"] == 3 and s["phase"] == "offer", "everybody: the third attacker is asked too")
	s = go(s, att("7h"), label)
	expect(s["turn"] == 1 and s["phase"] == "defend", "everybody: the defender answers the far attacker")
	s = go(s, beat("Kh", 1), label)
	expect(s["turn"] == 0 and s["passed"] == [], "everybody: and the offers start with the leader again")


# ---------------------------------------------------------------- the limit
func six_cards(bout: int, first_five: bool, expected: int) -> void:
	var attacker := ["6c", "6d", "6h", "7d", "7h", "8h", "8c"]
	var defender := ["7c", "8d", "9h", "9d", "10h", "Jh", "Ah"]
	var s := craft([attacker, defender], SPADES, [], {"first_five": first_five}, 0, bout)
	var label := "bout %d, first five %s" % [bout, first_five]
	expect(s["limit"] == expected, "%s: the limit is %d" % [label, expected])
	var pairs := [["6c", "7c"], ["6d", "8d"], ["6h", "9h"], ["7d", "9d"], ["7h", "10h"], ["8h", "Jh"]]
	for i in expected:
		expect(s["phase"] != "attack" or i == 0, "%s: the bout goes on before card %d" % [label, i + 1])
		s = go(s, att(pairs[i][0]), label)
		expect(s["table"].size() == i + 1, "%s: %d attack cards lie" % [label, i + 1])
		s = go(s, beat(pairs[i][1], i), label)
	expect(s["phase"] == "attack" and s["lead"] == 1 and s["table"] == [], "%s: card %d ends the bout at once" % [label, expected])
	expect((s["hands"][0] as Array).has(c("8c")), "%s: though the eight of clubs would still fit" % label)
	expect((s["discard"] as Array).has(c(pairs[expected - 1][1])), "%s: the cards are beaten" % label)


func limits() -> void:
	six_cards(1, true, 6)
	six_cards(0, true, 5)
	six_cards(0, false, 6)
	var small := craft([["6c", "6d", "6h", "7d"], ["7c", "8d", "Ah"]], SPADES)
	expect(small["limit"] == 3, "never more than the defender held when the bout began")
	var first := Rules.new_hand(4, 3, {})
	expect(first["limit"] == 5 and Rules.new_hand(4, 3, {"first_five": false})["limit"] == 6, "the first bout of a real hand: five, or six with the switch off")
	var short := craft([["6c", "6d", "6h"], ["Kh", "Qh"]], SPADES)
	expect(short["limit"] == 2, "a defender with two cards: two attack cards")
	short = go(short, att("6c"), "short")
	short = go(short, {"t": "take"}, "short")
	expect(short["phase"] == "offer" and short["taking"] and has_move(short, att("6d")), "after take a six may still come")
	short = go(short, att("6d"), "short")
	expect(short["phase"] == "attack" and (short["hands"][1] as Array).size() == 4, "two cards reached: picked up, the third six stays")
	expect((short["hands"][0] as Array) == [c("6h")] and short["lead"] == 0, "the attacker keeps the six of hearts and leads again")


# ---------------------------------------------------------------- taking
func taking() -> void:
	var s := craft([["6c", "6d", "7h", "Kh"], ["7c", "9h", "Qd", "Ad"]], SPADES)
	s = go(s, att("6c"), "taking")
	expect(has_move(s, {"t": "take"}) and has_move(s, beat("7c", 0)), "the defender may take although a card would beat")
	s = go(s, beat("7c", 0), "taking")
	s = go(s, att("6d"), "taking")
	expect(has_move(s, {"t": "take"}) and has_move(s, beat("Qd", 1)), "or take later in the bout")
	var before_discard: Array = s["discard"].duplicate()
	s = go(s, {"t": "take"}, "taking")
	expect(s["taking"] and s["phase"] == "offer" and s["turn"] == 0, "after take the attacker may still add")
	expect(has_move(s, att("7h")) and not has_move(s, att("Kh")) and has_move(s, {"t": "pass"}), "only ranks on the table")
	s = go(s, att("7h"), "taking")
	expect(s["phase"] == "offer" and s["turn"] == 0 and s["table"].size() == 3, "no answer is asked for; the attacker is asked again")
	expect(Rules.legal(s) == [{"t": "pass"}], "nothing else fits")
	s = go(s, {"t": "pass"}, "taking")
	var hand: Array = s["hands"][1]
	expect(sorted(hand) == sorted(cs(["9h", "Qd", "Ad", "6c", "7c", "6d", "7h"])), "the defender picks up everything, own card included")
	expect(s["discard"] == before_discard, "nothing goes to the discard pile")
	expect(sorted(s["seen"][1]) == sorted(cs(["6c", "7c", "6d", "7h"])), "everybody saw what was picked up")
	expect(s["lead"] == 0 and s["defender"] == 1 and s["phase"] == "attack", "the defender loses the turn: the player after attacks")
	expect(s["last_bout"]["taken"] == true and s["last_bout"]["defender"] == 1, "the last bout was taken")
	expect(not s["taking"] and s["table"] == [], "the table is clear")
	s = go(s, att("Kh"), "taking")
	s = go(s, {"t": "take"}, "taking")
	expect((s["hands"][0] as Array).is_empty() and s["phase"] == "over" and s["fool"] == 1, "the attacker is out, the taker is the fool")
	var three := craft([["6c", "9d"], ["7d", "8d", "Kd"], ["6h", "9h"]], SPADES)
	three = go(three, att("6c"), "three take")
	three = go(three, {"t": "take"}, "three take")
	expect(three["turn"] == 0, "three players: the leader is offered first after take")
	three = go(three, {"t": "pass"}, "three take")
	expect(three["turn"] == 2 and has_move(three, att("6h")), "then the next attacker")
	three = go(three, att("6h"), "three take")
	expect(three["turn"] == 0 and three["passed"] == [], "and the offers start again")
	three = go(three, {"t": "pass"}, "three take")
	three = go(three, {"t": "pass"}, "three take")
	expect(three["lead"] == 2 and three["defender"] == 0, "the player after the taker attacks")
	expect((three["hands"][1] as Array).size() == 5 and sorted(three["seen"][1]) == sorted(cs(["6c", "6h"])), "the taker holds both sixes, seen by all")
	var back := Rules.play(three, att("9h"))
	back = Rules.play(back, {"t": "take"})
	back = Rules.play(back, {"t": "pass"})
	expect(back["seen"][0] == [c("9h")], "a picked-up card is seen in the new hand")


# ---------------------------------------------------------------- transfer
func transfer() -> void:
	var hands := [["6c", "9d", "Kh"], ["6d", "7c", "Ah"], ["6h", "8c", "8d", "Qh"]]
	var off := go(craft(hands, SPADES), att("6c"), "transfer off")
	expect(not has_move(off, {"t": "transfer", "c": c("6d")}) and Rules.legal(off).size() == 2, "the switch is off: no transfer")
	var s := go(craft(hands, SPADES, [], {"transfer": true}), att("6c"), "transfer")
	expect(has_move(s, {"t": "transfer", "c": c("6d")}) and Rules.legal(s).size() == 3, "a card of the same rank may pass the attack on")
	expect(not has_move(s, {"t": "transfer", "c": c("7c")}), "another rank may not")
	s = go(s, {"t": "transfer", "c": c("6d")}, "transfer")
	expect(s["table"] == [[c("6c"), -1], [c("6d"), -1]], "the card lies beside the attack card")
	expect(s["lead"] == 1 and s["defender"] == 2 and s["turn"] == 2 and s["phase"] == "defend", "the one who transferred leads, the next player defends")
	expect(s["limit"] == 4, "the limit follows the new defender's hand")
	expect(not has_move(s, {"t": "transfer", "c": c("6h")}), "the next player holds two cards, three would lie: no second transfer")
	expect(has_move(s, beat("8c", 0)) and has_move(s, beat("8d", 1)) and not has_move(s, beat("8c", 1)), "each card is beaten on its own")
	s = go(s, beat("8d", 1), "transfer")
	expect(s["phase"] == "defend" and s["turn"] == 2, "one card is still unbeaten")
	s = go(s, beat("8c", 0), "transfer")
	expect(s["phase"] == "offer" and s["turn"] == 1 and Rules.throwers(s) == [1, 0], "the new leader is offered first")
	var rich := [["6c", "9d", "Kh", "Kd"], ["6d", "7c", "Ah"], ["6h", "8c", "8d", "Qh"]]
	var again := go(craft(rich, SPADES, [], {"transfer": true}), att("6c"), "second transfer")
	again = go(again, {"t": "transfer", "c": c("6d")}, "second transfer")
	expect(has_move(again, {"t": "transfer", "c": c("6h")}), "the next player holds three cards: the attack may be passed on again")
	var part := go(again, beat("8c", 0), "second transfer")
	expect(not has_move(part, {"t": "transfer", "c": c("6h")}), "after beating a card there is no transfer any more")
	again = go(again, {"t": "transfer", "c": c("6h")}, "second transfer")
	expect(again["lead"] == 2 and again["defender"] == 0 and again["table"].size() == 3, "round the table to the first attacker")
	expect(again["limit"] == 3 and Rules.legal(again).size() == 4, "who holds three cards and has no six to pass them on")
	expect(has_move(again, beat("9d", 1)) and has_move(again, beat("Kd", 1)) and has_move(again, beat("Kh", 2)) and has_move(again, {"t": "take"}), "and may beat them or take")
	var two := go(craft([["6c", "7h", "8h"], ["6s", "9c"]], SPADES, [], {"transfer": true}), att("6c"), "two transfer")
	expect(has_move(two, {"t": "transfer", "c": c("6s")}), "the six of trumps may be laid to transfer")
	two = go(two, {"t": "transfer", "c": c("6s")}, "two transfer")
	expect(two["lead"] == 1 and two["defender"] == 0 and two["limit"] == 2, "two players: the attack comes back")
	two = go(two, {"t": "take"}, "two transfer")
	expect(two["phase"] == "attack" and two["lead"] == 1 and (two["hands"][0] as Array).size() == 4, "two cards for a two-card hand: taken, the other leads")
	var poor := go(craft([["6c"], ["6d", "9c"]], SPADES, [], {"transfer": true}), att("6c"), "poor")
	expect(not has_move(poor, {"t": "transfer", "c": c("6d")}), "nobody left to pass the attack to")
	var first := go(craft([["6c", "9d"], ["6d", "7c", "Ah"], ["6h", "8c", "8d"]], SPADES, [], {"transfer": true}, 0, 0), att("6c"), "first bout")
	expect(has_move(first, {"t": "transfer", "c": c("6d")}), "a transfer is allowed in the first bout too")


# ---------------------------------------------------------------- drawing
func drawing() -> void:
	var hands := [["6c", "6d", "Kc", "Kd", "Kh", "Qc"], ["7c", "7d", "Qd", "Qh", "Jc", "Jd"], ["10d", "10h", "Jh", "8c", "8d", "7h"]]
	var s := craft(hands, SPADES, ["As", "9c", "9d", "9h", "10c"])
	s = go(s, att("6c"), "draw")
	s = go(s, beat("7c", 0), "draw")
	s = go(s, {"t": "pass"}, "draw")
	s = go(s, att("7h"), "draw")
	s = go(s, beat("Qh", 1), "draw")
	s = go(s, {"t": "pass"}, "draw")
	s = go(s, {"t": "pass"}, "draw")
	expect((s["hands"][0] as Array).back() == c("10c") and (s["hands"][0] as Array).size() == 6, "the attacker who led draws first")
	expect((s["hands"][2] as Array).back() == c("9h") and (s["hands"][2] as Array).size() == 6, "then the others clockwise")
	expect((s["hands"][1] as Array).slice(4) == cs(["9d", "9c"]), "the defender last, up to six")
	expect(s["talon"] == [c("As")] and Rules.view(s, 0)["trump_card"] == c("As"), "the trump card is still under the deck")
	expect(Rules.draw_order(craft(hands, SPADES, [], {}, 2)) == [2, 1, 0], "leader, the others clockwise, the defender last")
	expect(Rules.draw_order(craft(hands + [["9s"]], SPADES, [], {}, 1)) == [1, 3, 0, 2], "four players: the same order")
	s = go(s, att("Jc"), "draw")
	s = go(s, {"t": "take"}, "draw")
	s = go(s, {"t": "pass"}, "draw")
	s = go(s, {"t": "pass"}, "draw")
	expect((s["hands"][1] as Array).back() == c("As") and s["talon"] == [], "the trump card is drawn last")
	expect(Rules.view(s, 0)["trump_card"] == -1 and s["trump_card"] == c("As") and Rules.view(s, 0)["trump"] == 3, "and is then gone from the table; the suit stays")
	expect(s["out"] == [] and (s["hands"][2] as Array).size() == 7, "nobody is out while they hold cards")
	var thin := craft([["6c"], ["7c", "8c"]], SPADES, ["As", "Ks", "Qs"])
	thin = go(thin, att("6c"), "thin")
	expect(thin["out"] == [], "no cards, but the deck is not gone: not out")
	thin = go(thin, beat("7c", 0), "thin")
	expect(thin["hands"][0] == cs(["Qs", "Ks", "As"]) and (thin["hands"][1] as Array) == [c("8c")], "the attacker draws up to six while the deck lasts")
	expect(thin["out"] == [] and thin["lead"] == 1 and thin["phase"] == "attack", "and the hand goes on")


# ---------------------------------------------------------------- going out, the fool, a draw
func going_out() -> void:
	var s := craft([["6c"], ["7d", "8d"]], SPADES)
	s = go(s, att("6c"), "out")
	expect(s["out"] == [0], "the deck is gone: a player without cards is out")
	expect(Rules.legal(s) == [{"t": "take"}], "the defender cannot beat and must take")
	s = go(s, {"t": "take"}, "out")
	expect(s["phase"] == "over" and s["turn"] == -1 and s["fool"] == 1, "the last player holding cards is the fool")
	expect(Rules.legal(s).is_empty() and not s["epaulettes"] and s["out"] == [0], "the hand is over")
	expect(Rules.play(s, {"t": "take"}) == s and not Rules.is_legal(s, {"t": "pass"}), "nothing can be played any more")
	var even := craft([["6c"], ["7c"]], SPADES)
	even = go(even, att("6c"), "even")
	even = go(even, beat("7c", 0), "even")
	expect(even["phase"] == "over" and even["fool"] == -2 and even["out"] == [0, 1], "the last cards leave nobody holding any: a draw")
	expect(not even["epaulettes"] and Rules.view(even, 0)["turn"] == -1, "a draw has no fool")
	var left := craft([["6c", "Kh"], ["7c"]], SPADES)
	left = go(left, att("6c"), "left")
	left = go(left, beat("7c", 0), "left")
	expect(left["phase"] == "over" and left["fool"] == 0 and left["out"] == [1], "the defender goes out, the attacker is the fool")
	var three := craft([["6c"], ["7c", "9h"], ["8d", "10d"]], SPADES)
	three = go(three, att("6c"), "three out")
	three = go(three, beat("7c", 0), "three out")
	expect(three["turn"] == 2 and Rules.throwers(three) == [2], "a player who is out is not offered a throw-in")
	three = go(three, {"t": "pass"}, "three out")
	expect(three["lead"] == 1 and three["defender"] == 2 and three["phase"] == "attack", "the hand goes on between the two who hold cards")
	three = go(three, att("9h"), "three out")
	three = go(three, {"t": "take"}, "three out")
	expect(three["phase"] == "over" and three["fool"] == 2 and three["out"] == [0, 1], "out in order; the last one is the fool")
	var skip := craft([["6c", "Kc"], ["7c"], ["8d", "10d"]], SPADES)
	skip = go(skip, att("6c"), "skip")
	skip = go(skip, beat("7c", 0), "skip")
	expect(skip["out"] == [1] and skip["lead"] == 2 and skip["defender"] == 0, "a defender who goes out cannot attack: the next player does")


# ---------------------------------------------------------------- epaulettes
func epaulettes() -> void:
	var s := craft([["6c", "6d"], ["Kh", "Qh"]], SPADES)
	s = go(s, att("6c"), "epaulettes")
	s = go(s, {"t": "take"}, "epaulettes")
	s = go(s, att("6d"), "epaulettes")
	expect(s["phase"] == "over" and s["fool"] == 1 and s["epaulettes"], "the fool picks up two sixes last: epaulettes")
	var beaten := craft([["6c", "6d"], ["7c", "7d", "Kh"]], SPADES)
	beaten = go(beaten, att("6c"), "left with")
	beaten = go(beaten, beat("7c", 0), "left with")
	beaten = go(beaten, att("6d"), "left with")
	beaten = go(beaten, beat("7d", 1), "left with")
	expect(beaten["phase"] == "over" and beaten["fool"] == 1 and beaten["epaulettes"], "beating the last two sixes and still holding a card: epaulettes")
	var seven := craft([["7c", "6d"], ["6s", "Kh", "Qh"]], SPADES)
	seven = go(seven, att("7c"), "no epaulettes")
	seven = go(seven, beat("6s", 0), "no epaulettes")
	seven = go(seven, att("6d"), "no epaulettes")
	seven = go(seven, {"t": "take"}, "no epaulettes")
	expect(seven["phase"] == "over" and seven["fool"] == 1 and not seven["epaulettes"], "a seven and a six are no epaulettes")
	var sevens := craft([["7c", "7d"], ["Kh", "Qh", "Jh"]], SPADES)
	sevens = go(sevens, att("7c"), "sevens")
	sevens = go(sevens, {"t": "take"}, "sevens")
	sevens = go(sevens, att("7d"), "sevens")
	expect(sevens["phase"] == "over" and sevens["fool"] == 1 and not sevens["epaulettes"], "two sevens are no epaulettes")
	var one := craft([["6c"], ["Kh", "Qh"]], SPADES)
	one = go(one, att("6c"), "one six")
	one = go(one, {"t": "take"}, "one six")
	expect(one["fool"] == 1 and not one["epaulettes"], "one six is no pair")
	var other := craft([["6c", "6d", "Kh"], ["7c", "7d"]], SPADES)
	other = go(other, att("6c"), "attacker fool")
	other = go(other, beat("7c", 0), "attacker fool")
	other = go(other, att("6d"), "attacker fool")
	other = go(other, beat("7d", 1), "attacker fool")
	expect(other["fool"] == 0 and not other["epaulettes"], "the attacker who is the fool gets none")
	expect(other["lead"] == 0 and other["defender"] == 1 and other["turn"] == -1, "epaulettes change nothing else")


# ---------------------------------------------------------------- saves
## A real hand played with seeded random moves until the wanted moment.
func reach(players: int, seed_value: int, opts: Dictionary, want: Callable) -> Dictionary:
	for attempt in 400:
		var s := Rules.new_hand(players, seed_value + attempt, opts)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value + attempt
		for _k in 400:
			if want.call(s):
				return s
			var moves := Rules.legal(s)
			if moves.is_empty():
				break
			s = Rules.play(s, moves[rng.randi() % moves.size()])
	expect(false, "a position for the save test was reached")
	return Rules.new_hand(players, seed_value, opts)


func broken(base: Dictionary, what: String, change: Callable) -> void:
	var copy: Dictionary = base.duplicate(true)
	change.call(copy)
	expect(not Rules.valid(copy), "a save with %s is refused" % what)


func saves() -> void:
	for junk: Variant in [null, 5, "hand", [], {}, 1.5, true, [1, 2], {"v": 1}]:
		expect(not Rules.valid(junk), "not a save: %s" % [junk])
		expect(Rules.normalised(junk) is Dictionary, "normalised never fails: %s" % [junk])
	var mid := reach(3, 100, {}, func(s: Dictionary) -> bool:
		return s["phase"] == "defend" and s["bout"] >= 2 and s["talon"].size() >= 4 and s["table"].size() == 2 and not s["discard"].is_empty())
	var offer := reach(4, 200, {}, func(s: Dictionary) -> bool: return s["phase"] == "offer" and not s["taking"] and s["bout"] >= 1)
	var takes := reach(3, 300, {}, func(s: Dictionary) -> bool: return s["phase"] == "offer" and s["taking"])
	var lead := reach(3, 400, {}, func(s: Dictionary) -> bool: return s["phase"] == "attack" and s["bout"] >= 3 and not (s["seen"][s["defender"]] as Array).is_empty())
	var late := reach(4, 500, {}, func(s: Dictionary) -> bool: return s["phase"] != "over" and s["out"].size() >= 1)
	var over := reach(3, 600, {}, func(s: Dictionary) -> bool: return s["phase"] == "over" and s["fool"] >= 0)
	for good: Dictionary in [mid, offer, takes, lead, late, over]:
		expect(Rules.valid(good), "a played position is a valid save (%s)" % good["phase"])
		var loaded: Variant = JSON.parse_string(JSON.stringify(good))
		expect(typeof(loaded["turn"]) == TYPE_FLOAT, "JSON brings numbers back as floats")
		expect(Rules.valid(loaded), "a save read back from JSON is valid (%s)" % good["phase"])
		expect(Rules.normalised(loaded) == good and typeof(Rules.normalised(loaded)["turn"]) == TYPE_INT, "normalised() gives the ints back")
		expect(Rules.legal(Rules.normalised(loaded)) == Rules.legal(good), "and it plays on the same")
	broken_types(mid)
	broken_cards(mid)
	broken_flow(mid, offer, takes, lead, late)
	broken_end(over)


func broken_types(mid: Dictionary) -> void:
	for key: String in mid.keys():
		broken(mid, "no \"%s\"" % key, func(d: Dictionary) -> void: d.erase(key))
	broken(mid, "another version", func(d: Dictionary) -> void: d["v"] = 2)
	broken(mid, "a seed in words", func(d: Dictionary) -> void: d["seed"] = "12")
	broken(mid, "half a seed", func(d: Dictionary) -> void: d["seed"] = float(d["seed"]) + 0.5)
	broken(mid, "another seed", func(d: Dictionary) -> void: d["seed"] = int(d["seed"]) + 1)
	broken(mid, "five players", func(d: Dictionary) -> void: d["players"] = 5)
	broken(mid, "one player", func(d: Dictionary) -> void: d["players"] = 1)
	broken(mid, "a missing switch", func(d: Dictionary) -> void: d["opts"].erase("first_five"))
	broken(mid, "a switch that is a number", func(d: Dictionary) -> void: d["opts"]["transfer"] = 0)
	broken(mid, "switches that are a list", func(d: Dictionary) -> void: d["opts"] = [])
	broken(mid, "a hand that is a word", func(d: Dictionary) -> void: d["hands"][0] = "cards")
	broken(mid, "hands that are a number", func(d: Dictionary) -> void: d["hands"] = 3)
	broken(mid, "half a card", func(d: Dictionary) -> void: d["hands"][0][0] = float(d["hands"][0][0]) + 0.5)
	broken(mid, "a card that is a word", func(d: Dictionary) -> void: d["discard"][0] = "6c")
	broken(mid, "\"taking\" as a number", func(d: Dictionary) -> void: d["taking"] = 0)
	broken(mid, "\"epaulettes\" as a word", func(d: Dictionary) -> void: d["epaulettes"] = "no")
	broken(mid, "a limit that is not a number", func(d: Dictionary) -> void: d["limit"] = NAN)
	broken(mid, "an endless turn", func(d: Dictionary) -> void: d["turn"] = INF)
	broken(mid, "a phase that is a number", func(d: Dictionary) -> void: d["phase"] = 1)
	broken(mid, "an unknown phase", func(d: Dictionary) -> void: d["phase"] = "sleep")
	broken(mid, "a last bout without \"taken\"", func(d: Dictionary) -> void: d["last_bout"].erase("taken"))
	broken(mid, "a last bout that is a list", func(d: Dictionary) -> void: d["last_bout"] = [])
	broken(mid, "a last bout by seat 7", func(d: Dictionary) -> void: d["last_bout"]["defender"] = 7)
	broken(mid, "a table that is a word", func(d: Dictionary) -> void: d["table"] = "6c")


func broken_cards(mid: Dictionary) -> void:
	broken(mid, "the deck order turned round", func(d: Dictionary) -> void: d["deck_order"].reverse())
	broken(mid, "a short deck order", func(d: Dictionary) -> void: d["deck_order"].pop_back())
	broken(mid, "a card twice", func(d: Dictionary) -> void: d["hands"][0][0] = d["hands"][1][0])
	broken(mid, "a card missing", func(d: Dictionary) -> void: d["discard"].pop_back())
	broken(mid, "card 36", func(d: Dictionary) -> void: d["hands"][0][0] = 36)
	broken(mid, "card -1 in a hand", func(d: Dictionary) -> void: d["hands"][0][0] = -1)
	broken(mid, "a hand too few", func(d: Dictionary) -> void: d["discard"].append_array(d["hands"].pop_back()))
	broken(mid, "the deck in another order", func(d: Dictionary) -> void: d["talon"].reverse())
	broken(mid, "a deck card swapped with a hand card", func(d: Dictionary) -> void:
		var held: int = d["talon"][1]
		d["talon"][1] = d["hands"][0][0]
		d["hands"][0][0] = held)
	broken(mid, "another trump suit", func(d: Dictionary) -> void: d["trump"] = (int(d["trump"]) + 1) % 4)
	broken(mid, "trump suit 4", func(d: Dictionary) -> void: d["trump"] = 4)
	broken(mid, "another trump card", func(d: Dictionary) -> void: d["trump_card"] = (int(d["trump_card"]) + 1) % 36)
	broken(mid, "a seen card nobody holds there", func(d: Dictionary) -> void: d["seen"][0] = [d["hands"][1][0]])
	broken(mid, "a seen card twice", func(d: Dictionary) -> void: d["seen"][0] = [d["hands"][0][0], d["hands"][0][0]])
	broken(mid, "seen for two seats only", func(d: Dictionary) -> void: d["seen"].pop_back())
	broken(mid, "three cards in one place on the table", func(d: Dictionary) -> void: d["table"][0].append(d["discard"].pop_back()))
	broken(mid, "one card in a place on the table", func(d: Dictionary) -> void: d["discard"].append(d["table"][0].pop_front()))
	broken(mid, "no attack card under a defence card", func(d: Dictionary) -> void:
		d["discard"].append(d["table"][0][0])
		d["table"][0][0] = -1)
	broken(mid, "a defence card that does not beat", func(d: Dictionary) -> void:
		var pair: Array = d["table"][0]
		pair.reverse())


func broken_flow(mid: Dictionary, offer: Dictionary, takes: Dictionary, lead: Dictionary, late: Dictionary) -> void:
	broken(mid, "leader 3 of three", func(d: Dictionary) -> void: d["lead"] = 3)
	broken(mid, "leader -1", func(d: Dictionary) -> void: d["lead"] = -1)
	broken(mid, "a leader who defends", func(d: Dictionary) -> void: d["lead"] = d["defender"])
	broken(mid, "defender 9", func(d: Dictionary) -> void: d["defender"] = 9)
	broken(mid, "\"taking\" while the defender still answers", func(d: Dictionary) -> void: d["taking"] = true)
	broken(mid, "somebody passed while a card is unbeaten", func(d: Dictionary) -> void: d["passed"] = [d["lead"]])
	broken(mid, "the defender among those who passed", func(d: Dictionary) -> void: d["passed"] = [d["defender"]])
	broken(mid, "limit 0", func(d: Dictionary) -> void: d["limit"] = 0)
	broken(mid, "limit 7", func(d: Dictionary) -> void: d["limit"] = 7)
	broken(mid, "a limit below the cards on the table", func(d: Dictionary) -> void: d["limit"] = 1)
	broken(mid, "bout -1", func(d: Dictionary) -> void: d["bout"] = -1)
	broken(mid, "bout 0 after cards were beaten", func(d: Dictionary) -> void: d["bout"] = 0)
	broken(mid, "no last bout in a later bout", func(d: Dictionary) -> void: d["last_bout"] = {})
	broken(mid, "the wrong player to move", func(d: Dictionary) -> void: d["turn"] = d["lead"])
	broken(mid, "nobody to move", func(d: Dictionary) -> void: d["turn"] = -1)
	broken(mid, "seat 3 of three to move", func(d: Dictionary) -> void: d["turn"] = 3)
	broken(mid, "\"over\" with cards on the table", func(d: Dictionary) -> void: d["phase"] = "over")
	broken(mid, "\"attack\" with cards on the table", func(d: Dictionary) -> void: d["phase"] = "attack")
	broken(mid, "\"offer\" with a card unbeaten", func(d: Dictionary) -> void: d["phase"] = "offer")
	broken(mid, "a fool while the hand is played", func(d: Dictionary) -> void: d["fool"] = 0)
	broken(mid, "a draw while the hand is played", func(d: Dictionary) -> void: d["fool"] = -2)
	broken(mid, "fool 5", func(d: Dictionary) -> void: d["fool"] = 5)
	broken(mid, "epaulettes while the hand is played", func(d: Dictionary) -> void: d["epaulettes"] = true)
	broken(mid, "somebody out who holds cards", func(d: Dictionary) -> void: d["out"] = [d["lead"]])
	broken(mid, "seat 8 out", func(d: Dictionary) -> void: d["out"] = [8])
	broken(mid, "an empty last table", func(d: Dictionary) -> void: d["last_bout"]["table"] = [])
	broken(mid, "a thrown-in rank that was never on the table", func(d: Dictionary) -> void:
		var pair: Array = d["table"][1]
		for i in d["discard"].size():
			if not Rules._fits(d["discard"][i], [d["table"][0]]):
				var held: int = pair[0]
				pair[0] = d["discard"][i]
				d["discard"][i] = held
				return)
	broken(mid, "a defender without cards", func(d: Dictionary) -> void:
		d["discard"].append_array(d["hands"][d["defender"]])
		d["hands"][d["defender"]] = [])
	broken(offer, "the defender asked to throw in", func(d: Dictionary) -> void: d["turn"] = d["defender"])
	broken(offer, "\"taking\" with nothing unbeaten", func(d: Dictionary) -> void: d["taking"] = true)
	broken(offer, "the one to move among those who passed", func(d: Dictionary) -> void: d["passed"].append(d["turn"]))
	broken(offer, "the same seat passed twice", func(d: Dictionary) -> void: d["passed"] = [d["lead"], d["lead"]])
	broken(offer, "an offer at the limit", func(d: Dictionary) -> void: d["limit"] = d["table"].size())
	broken(offer, "\"defend\" with nothing unbeaten", func(d: Dictionary) -> void:
		d["phase"] = "defend"
		d["turn"] = d["defender"])
	broken(takes, "a taker who stopped taking", func(d: Dictionary) -> void: d["taking"] = false)
	broken(lead, "a lead by the wrong seat", func(d: Dictionary) -> void: d["turn"] = d["defender"])
	broken(lead, "a defender who is not the next player", func(d: Dictionary) -> void: d["defender"] = (int(d["lead"]) + 2) % 3)
	broken(lead, "\"taking\" before the lead", func(d: Dictionary) -> void: d["taking"] = true)
	broken(lead, "a pass before the lead", func(d: Dictionary) -> void: d["passed"] = [d["lead"]])
	broken(lead, "a limit that is not the defender's", func(d: Dictionary) -> void: d["limit"] = 6 if int(d["limit"]) < 6 else 5)
	broken(lead, "a seen card moved to the discard pile", func(d: Dictionary) -> void:
		var seat: int = d["defender"]
		d["hands"][seat].erase(d["seen"][seat][0])
		d["discard"].append(d["seen"][seat][0]))
	var fresh := Rules.new_hand(3, 9, {})
	broken(fresh, "a short hand while the deck lasts", func(d: Dictionary) -> void:
		d["bout"] = 1
		d["last_bout"] = {"table": [[d["hands"][0][0], -1]], "taken": true, "defender": 0}
		d["discard"].append(d["hands"][d["lead"]].pop_back()))
	broken(fresh, "a discard pile before the first bout ended", func(d: Dictionary) -> void: d["discard"].append(d["hands"][d["lead"]].pop_back()))
	broken(fresh, "limit 6 in a first bout of five", func(d: Dictionary) -> void: d["limit"] = 6)
	broken(late, "a player who is out but not listed", func(d: Dictionary) -> void: d["out"] = [])
	broken(late, "somebody out while the deck lasts", func(d: Dictionary) -> void: d["talon"] = [d["discard"].pop_back()])


func broken_end(over: Dictionary) -> void:
	broken(over, "no fool at the end", func(d: Dictionary) -> void: d["fool"] = -1)
	broken(over, "the wrong fool", func(d: Dictionary) -> void: d["fool"] = (int(d["fool"]) + 1) % 3)
	broken(over, "a draw although somebody holds cards", func(d: Dictionary) -> void: d["fool"] = -2)
	broken(over, "a move after the end", func(d: Dictionary) -> void: d["turn"] = 0)
	broken(over, "the wrong epaulettes", func(d: Dictionary) -> void: d["epaulettes"] = not d["epaulettes"])
	broken(over, "the fool listed as out", func(d: Dictionary) -> void: d["out"].append(d["fool"]))
	broken(over, "a winner not listed as out", func(d: Dictionary) -> void: d["out"].pop_back())
	broken(over, "an end in the middle of a bout", func(d: Dictionary) -> void: d["phase"] = "defend")
	broken(over, "an end without a last bout", func(d: Dictionary) -> void: d["last_bout"] = {})
	broken(over, "an end while somebody is taking", func(d: Dictionary) -> void: d["taking"] = true)


# ---------------------------------------------------------------- what a seat may know
func views() -> void:
	var s := reach(4, 700, {"transfer": true}, func(x: Dictionary) -> bool: return x["phase"] == "offer" and x["bout"] >= 2)
	for seat in 4:
		var v := Rules.view(s, seat)
		var keys := v.keys()
		keys.sort()
		expect(keys == VIEW_KEYS, "the view has exactly its twenty entries")
		expect(v["seat"] == seat and v["hand"] == s["hands"][seat], "a seat sees its own hand")
		for other in 4:
			expect(v["counts"][other] == (s["hands"][other] as Array).size(), "and how many cards each player holds")
		expect(v["talon_count"] == (s["talon"] as Array).size() and v["trump_card"] == s["trump_card"], "the size of the deck and the trump card")
		expect(v["table"] == s["table"] and v["discard"] == s["discard"] and v["seen"] == s["seen"], "the table, the discard pile, what was picked up")
		for key: String in ["players", "opts", "trump", "lead", "defender", "taking", "passed", "limit", "bout", "turn", "phase", "out"]:
			expect(v[key] == s[key], "the view repeats \"%s\"" % key)
		for hidden: String in ["hands", "talon", "deck_order", "seed", "fool", "epaulettes", "last_bout", "v"]:
			expect(not v.has(hidden), "the view has no \"%s\"" % hidden)
		var text := JSON.stringify(v)
		var copy: Dictionary = s.duplicate(true)
		(v["hand"] as Array).clear()
		(v["table"] as Array).clear()
		(v["seen"][0] as Array).append(99)
		v["opts"]["transfer"] = false
		expect(s == copy, "changing a view never changes the state")
		expect(Rules.legal_in_view(Rules.view(s, seat)) == (Rules.legal(s) if seat == int(s["turn"]) else []), "legal_in_view is legal() for the seat to move, nothing for the others")
		expect(text == JSON.stringify(Rules.view(s, seat)), "the same view every time")


# ---------------------------------------------------------------- small helpers
func helpers() -> void:
	expect(Rules.card_name_key(c("10h")) == ["10", "hearts"] and Rules.card_name_key(0) == ["6", "clubs"], "card names")
	expect(Rules.card_name_key(35) == ["A", "spades"] and Rules.card_name_key(c("Jd")) == ["J", "diamonds"], "card names, high end")
	var hand := cs(["As", "6c", "Kh", "7d", "6h", "9c", "6d"])
	expect(Rules.sort_hand(hand, 1) == cs(["6c", "9c", "6h", "Kh", "As", "6d", "7d"]), "sorted by suit, trumps last, low to high")
	expect(Rules.sort_hand(hand, 3) == cs(["6c", "9c", "6d", "7d", "6h", "Kh", "As"]), "spades trump: already last")
	expect(hand == cs(["As", "6c", "Kh", "7d", "6h", "9c", "6d"]), "sorting leaves the hand alone")
	var s := Rules.new_hand(2, 8, {})
	var first: Dictionary = Rules.legal(s)[0]
	expect(Rules.is_legal(s, {"t": "attack", "c": float(first["c"])}), "a move read from JSON is understood")
	for bad: Dictionary in [{}, {"t": "attack"}, {"t": "attack", "c": 99}, {"t": "attack", "c": "6"}, {"t": "take"}, {"t": "pass"},
			{"t": "defend", "c": first["c"], "on": 0}, {"t": "fly", "c": first["c"]}, {"t": 5}, {"c": first["c"]}, {"t": "attack", "c": 1.5}]:
		expect(not Rules.is_legal(s, bad), "not a legal move: %s" % [bad])
		expect(Rules.play(s, bad) == s, "an illegal move changes nothing: %s" % [bad])
	var other: int = -1
	for card in 36:
		if not (s["hands"][s["turn"]] as Array).has(card):
			other = card
	expect(not Rules.is_legal(s, {"t": "attack", "c": other}), "a card of somebody else cannot be led")
	var played := Rules.play(s, first)
	(played["hands"][0] as Array).clear()
	expect((s["hands"][0] as Array).size() == 6, "play() returns a copy")


# ---------------------------------------------------------------- simulation
func simulate(with_ai: bool) -> void:
	var kind := "computer players" if with_ai else "random moves"
	for n: int in [2, 3, 4]:
		for combo in 8:
			var opts := {"transfer": combo & 1 == 1, "neighbours_only": combo & 2 == 2, "first_five": combo & 4 == 4}
			var fools := 0
			for h in 150:
				var seed_value := n * 100000 + combo * 1000 + h + (500 if with_ai else 0)
				var fool := one_hand(n, seed_value, opts, with_ai, h)
				fools += 1 if fool >= 0 else 0
			expect(fools > 100, "%s, %d players, switches %d: most hands have a fool (%d of 150)" % [kind, n, combo, fools])


func one_hand(n: int, seed_value: int, opts: Dictionary, with_ai: bool, h: int) -> int:
	var label := "%d players seed %d" % [n, seed_value]
	var s := Rules.new_hand(n, seed_value, opts, -1, (h % (n + 1)) - 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var moves := 0
	var room: int = (s["hands"][s["defender"]] as Array).size()
	while s["phase"] != "over" and moves < 2000:
		var legal := Rules.legal(s)
		var seat: int = s["turn"]
		sure(not legal.is_empty(), label, "a move exists while the hand is played", moves)
		sure(Rules.legal_in_view(Rules.view(s, seat)) == legal, label, "legal_in_view equals legal", moves)
		if legal.is_empty():
			break
		var move: Dictionary = legal[rng.randi() % legal.size()]
		if with_ai:
			move = AI.choose(Rules.view(s, seat), (seat + h) % 3, seed_value)
			sure(Rules.is_legal(s, move), label, "the computer's move is legal", moves, move)
		var before := s
		s = Rules.play(s, move)
		moves += 1
		sure(Rules.valid(s), label, "a valid save after the move", moves, move)
		sure(all_cards(s) == full_deck, label, "all 36 cards after the move", moves, move)
		if s["phase"] == "attack" or move["t"] == "transfer":
			room = (s["hands"][s["defender"]] as Array).size()
		sure(referee(before, move, s, room), label, "the referee agrees", moves, move)
	longest = maxi(longest, moves)
	expect(s["phase"] == "over", "%s: the hand ends within 2,000 moves" % label)
	if s["phase"] != "over":
		return -1
	var holders: Array = []
	for seat in n:
		if not (s["hands"][seat] as Array).is_empty():
			holders.append(seat)
	expect(holders == ([s["fool"]] if int(s["fool"]) >= 0 else []), "%s: only the fool holds cards at the end" % label)
	expect((s["talon"] as Array).is_empty() and (s["table"] as Array).is_empty(), "%s: deck and table are empty at the end" % label)
	return s["fool"]


## The test's own account of one move: the limit, the deck, the draw and whose turn it may be.
func referee(before: Dictionary, move: Dictionary, s: Dictionary, room: int) -> bool:
	var table: Array = s["table"]
	var cap := 5 if int(s["bout"]) == 0 and s["opts"]["first_five"] else 6
	if table.size() > cap or table.size() > room:
		return false
	if (s["talon"] as Array).size() > (before["talon"] as Array).size() or (s["discard"] as Array).size() < (before["discard"] as Array).size():
		return false
	if move["t"] == "transfer" and not s["opts"]["transfer"]:
		return false
	if s["phase"] == "over":
		return true
	var turn: int = s["turn"]
	if (s["hands"][turn] as Array).is_empty() or (s["out"] as Array).has(turn):
		return false
	if s["phase"] == "attack" and not (s["talon"] as Array).is_empty():
		for hand: Array in s["hands"]:
			if hand.size() < 6:
				return false
	if s["phase"] == "offer" and s["opts"]["neighbours_only"] and int(s["players"]) == 4:
		if turn == (int(s["defender"]) + 2) % 4 and (s["out"] as Array).is_empty() and not (s["hands"][(int(s["defender"]) + 3) % 4] as Array).is_empty() and not (s["hands"][(int(s["defender"]) + 1) % 4] as Array).is_empty():
			return false
	return (s["phase"] == "defend") == (turn == int(s["defender"]))
