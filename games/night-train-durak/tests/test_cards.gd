extends SceneTree
## The deck: 36 different faces and the back draw without error at three sizes, the pip
## patterns are the usual ones, every card button says its rank and suit, and in a fanned hand
## every index stays on the screen and uncovered. (Pixels are not compared here: a headless
## run has no renderer. The faces are looked at in captures.) Prints checks=N failures=M.
const Cards = preload("res://scripts/cards.gd")
const CardView = preload("res://scripts/card_view.gd")
const Words = preload("res://scripts/words.gd")
const Rules = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const Display = preload("res://scripts/kit/display.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("FAIL: watchdog")
		quit(1))
	call_deferred("_run")


func _done() -> void:
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)


func _scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	return scene

var drawn := 0


class Sheet extends Control:
	var w := 60.0
	var four := false
	var count := 0
	func _draw() -> void:
		for card in 36:
			Cards.face(self, Rect2(Vector2((card % 9) * (w + 2), (card / 9) * (w * 1.4 + 2)), Vector2(w, w * 1.4)), card, four)
			count += 1
		Cards.back(self, Rect2(0, 0, w, w * 1.4))
		Cards.place(self, Rect2(0, 0, w, w * 1.4), Color.BLACK)
		count += 1


func _run() -> void:
	Save.clear()
	Display.clear_saved()
	root.size = Vector2i(375, 667)
	# Each card is its own: rank text, suit and pattern.
	var seen := {}
	for card in 36:
		var key := "%s/%d" % [Cards.RANKS[Cards.rank_of(card)], Cards.suit_of(card)]
		expect(not seen.has(key), "card %d is not a second %s" % [card, key])
		seen[key] = true
		expect(Cards.RANKS[Cards.rank_of(card)] == Rules.RANKS[Rules.rank_of(card)] and Cards.suit_of(card) == Rules.suit_of(card), "card %d: the picture agrees with the rules" % card)
	for rank in 5:
		var places: Array = Cards.LAYOUTS[rank]
		expect(places.size() == rank + 6, "the %s has %d pips" % [Cards.RANKS[rank], rank + 6])
		var mirrored := true
		for p in places:
			var twin := false
			for q in places:
				twin = twin or (int(q[0]) == -int(p[0]) and absf(float(q[1]) - float(p[1])) < 0.001) or int(p[0]) == 0
			mirrored = mirrored and twin
		expect(mirrored, "the %s is laid out left and right alike" % Cards.RANKS[rank])
	expect(Cards.ink(2, false) == Cards.ink(1, false) and Cards.ink(0, false) == Cards.ink(3, false) and Cards.ink(2, false) != Cards.ink(3, false), "two inks: red and black")
	var four := {}
	for suit in 4:
		four[Cards.ink(suit, true)] = true
	expect(four.size() == 4, "the four-colour deck has four inks")
	# Drawing: every face, the back and an empty place, at three sizes, both decks, both contrasts.
	for hc in [false, true]:
		Display.high_contrast = hc
		for w in [34.0, 52.0, 84.0]:
			for is_four in [false, true]:
				var sheet := Sheet.new()
				sheet.w = w
				sheet.four = is_four
				sheet.size = Vector2(800, 600)
				root.add_child(sheet)
				await process_frame
				await process_frame
				drawn += sheet.count
				expect(sheet.count >= 37, "37 drawings at %d px%s%s ran (%d)" % [int(w), " four-colour" if is_four else "", " high contrast" if hc else "", sheet.count])
				sheet.queue_free()
	Display.high_contrast = false
	# The name a screen reader says.
	var names := {}
	for card in 36:
		var view: Button = CardView.new()
		root.add_child(view)
		view.show_card(card)
		var parts := Rules.card_name_key(card)
		var rank_word: String = Words.RANK_NAMES[card % 9]
		expect(view.accessibility_name == "%s of %s" % [rank_word, parts[1]], "card %d is called %s of %s (%s)" % [card, rank_word, parts[1], view.accessibility_name])
		expect(rank_word == parts[0] or rank_word.left(1) == parts[0], "the word %s stands for %s" % [rank_word, parts[0]])
		names[view.accessibility_name] = true
		expect(view.text == "", "a card is a picture, not a caption")
		view.queue_free()
	expect(names.size() == 36, "36 different names")
	# A fanned hand: every index on the screen, and not under the next card.
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 4: await process_frame
	var view_rect := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	for count in [6, 12, 24]:
		var s: Dictionary = Rules.new_hand(2, 4, {"transfer": false, "neighbours_only": false, "first_five": true})
		while (s["hands"][0] as Array).size() < count:
			(s["hands"][0] as Array).append((s["talon"] as Array).pop_back())
		main.game = s
		main._show_now()
		for i in 3: await process_frame
		var hand: Control = main.stage.hand
		var order: Array = hand.order
		expect(order.size() == count, "%d cards are in the fan" % count)
		var per: int = hand.plan(count, hand.size.x, hand.tall)[1]
		for i in order.size():
			var c: Control = hand.node_of(order[i])
			var r := c.get_global_rect()
			var index := Rect2(r.position, Vector2(r.size.x * 0.26, r.size.y * 0.42))
			expect(view_rect.encloses(index), "%d cards: the index of card %d is on the screen (%s)" % [count, i, index])
			var same_row := (i + 1) % per != 0 and i + 1 < order.size()
			if same_row:
				var next: Control = hand.node_of(order[i + 1])
				expect(next.get_global_rect().position.x - r.position.x >= r.size.x * 0.24, "%d cards: the index of card %d is not under the next card (%d px)" % [count, i, int(next.get_global_rect().position.x - r.position.x)])
	main.queue_free()
	await process_frame
	Save.clear()
	print("drawings=%d" % drawn)
	_done()
