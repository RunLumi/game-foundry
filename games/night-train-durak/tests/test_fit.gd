extends SceneTree
## Fit: at 375x600, 375x667, 414x896 and 430x932, with 6 to 25 cards in hand under a full table,
## Larger text off and on, no visible control of the play screen passes the edge of the screen,
## nothing scrolls, every button that can be pressed is at least 44 px, the table cards are full
## faces of 44 px or more, every hand card shows 44 px and its index, the glasses stay inside the
## rim, and the glasses follow the number of players. The pages are checked for width as well.
## Prints checks=N failures=M.
const Rules = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const Display = preload("res://scripts/kit/display.gd")
const Qa = preload("res://scripts/qa.gd")
const Cards = preload("res://scripts/cards.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(400.0).timeout.connect(func() -> void:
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


func _state(count: int, players: int) -> Dictionary:
	return Qa.stuffed_state(count, players)


## What a card of the hand shows of itself: the largest square at its top left corner that no card drawn after
## it covers, and whether its corner index (rank and suit mark) is free.
func _shown(hand: Control, i: int) -> Array:
	var order: Array = hand.order
	var c: Control = hand.node_of(order[i])
	var r := c.get_global_rect()
	var index := Rect2(r.position, Cards.index_size(r.size.x, int(order[i]) % 9 >= 5 and int(order[i]) % 9 <= 7))
	var free := minf(r.size.x, r.size.y)
	var index_free := true
	for k in hand.get_child_count():
		var other := hand.get_child(k) as Control
		if other == c or not other.visible or other.get_index() < c.get_index():
			continue
		var o := other.get_global_rect()
		if o.intersects(index):
			index_free = false
		# How large a square at r's corner stays clear of o.
		var reach := maxf(o.position.x - r.position.x, o.position.y - r.position.y)
		if o.end.x > r.position.x and o.end.y > r.position.y:
			free = minf(free, maxf(0.0, reach))
	return [free, index_free]


func _run() -> void:
	Save.clear()
	Display.clear_saved()
	var main := _scene()
	for i in 4: await process_frame
	main.qa_reset(3)
	var tall_seen := 0
	for large in [false, true]:
		Display.set_large_text(large)
		Display.apply(main)
		for screen in [Vector2i(375, 600), Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932)]:
			root.size = screen
			for count in [6, 7, 8, 9, 12, 13, 16, 17, 20, 24, 25]:
				for players in ([2, 3, 4] if count == 6 else ([2] if count == 25 else [4])):
					main.game = _state(count, players)
					main.data["stats"]["teas"] = 3
					main.picked = (main.game["hands"][0] as Array)[0]
					main._show_now()
					for i in 4: await process_frame
					var label := "%dx%d, %d cards, %d players%s" % [screen.x, screen.y, count, players, ", larger text" if large else ""]
					var view := Rect2(Vector2.ZERO, main.get_viewport().get_visible_rect().size)
					var out: Array = []
					var small: Array = []
					for node in main.stage.find_children("*", "Control", true, false):
						var c := node as Control
						if not c.is_visible_in_tree() or c.size.x <= 0.0 or c.size.y <= 0.0 or c == main.stage.ghosts:
							continue
						var r := c.get_global_rect()
						if r.position.x < -1.0 or r.position.y < -1.0 or r.end.x > view.size.x + 1.0 or r.end.y > view.size.y + 1.0:
							out.append("%s %s in %s %s" % [c.get_class(), c.name, c.get_parent().get_script().resource_path.get_file() if c.get_parent().get_script() != null else c.get_parent().name, r])
						if c is BaseButton and not (c as BaseButton).disabled and c.mouse_filter != Control.MOUSE_FILTER_IGNORE and (c.size.x < 43.5 or c.size.y < 43.5):
							small.append("%s %s" % [c.name, c.size])
					expect(out.is_empty(), "%s: everything is on the screen; outside: %s" % [label, ", ".join(out.slice(0, 4))])
					expect(small.is_empty(), "%s: touch targets are 44 px; small: %s" % [label, ", ".join(small.slice(0, 4))])
					expect(main.stage.size.y <= view.size.y + 1.0 and not main.scroll.get_v_scroll_bar().visible, "%s: the play screen does not scroll" % label)
					var status: Label = main.stage.status
					expect(status.get_line_count() * status.get_line_height() <= status.size.y + 2.0, "%s: the status line fits its band" % label)
					var hand: Control = main.stage.hand
					var table: Control = main.stage.table
					var hand_top: float = hand.get_global_rect().position.y
					expect(table.get_global_rect().end.y <= hand_top + 4.0, "%s: the table ends above the hand" % label)
					var by: float = main.stage.main_btn.get_global_rect().position.y
					for card: int in hand.order:
						var r: Rect2 = hand.node_of(card).get_global_rect()
						if r.position.y + r.size.y * 0.42 > by:
							expect(false, "%s: the index of a hand card is under the buttons" % label)
							break
					# The table: full faces at every size (a card under 44 px would be drawn as rank over one pip),
					# all six pairs between the glasses and the status line, clear of the deck and the pile.
					var cw: float = table.card_w
					expect(cw >= 44.0 and (table.attack[0] as Control).size.x >= 44.0, "%s: table cards are full faces, 44 px or wider (%d)" % [label, int(cw)])
					var field := Rect2(table.global_position + Vector2(6.0, table.head - 2.0), Vector2(table.size.x - 12.0, table.size.y - table.head - table.foot - 4.0))
					var pairs_ok := true
					for i in 6:
						for c: Control in [table.attack[i], table.defence[i]]:
							var r := c.get_global_rect()
							# A slanted defence card reaches a little past its own rectangle.
							pairs_ok = pairs_ok and r.position.x >= field.position.x and r.end.x <= field.end.x and r.position.y >= field.position.y and r.end.y <= field.end.y + (6.0 if c == table.defence[i] else 0.0)
							pairs_ok = pairs_ok and not r.intersects((table.discard as Control).get_global_rect()) and not r.intersects((table.deck as Control).get_global_rect().grow(-2.0))
					expect(pairs_ok, "%s: six attack and defence pairs lie on the table, clear of deck and pile" % label)
					expect((table.deck as Control).get_global_rect().end.y <= field.end.y + 1.0 and (table.deck as Control).get_global_rect().position.y >= field.position.y - 1.0, "%s: the deck lies on the table" % label)
					if count == 6 and players == 2 and not large and screen.y >= 896:
						tall_seen += 1
						# The window is stretched from a 375 px wide layout: 64 px here are about 70 on a 414 px phone.
						expect(cw >= 64.0, "%s: a tall screen gets large table cards (%d px of a 375 px wide layout)" % [label, int(cw)])
						var used: float = (table.attack[5] as Control).get_global_rect().end.y - (table.deck as Control).get_global_rect().position.y
						expect(used >= field.size.y * 0.8, "%s: the table is filled from top to bottom (%d of %d px)" % [label, int(used), int(field.size.y)])
					# The hand: up to 24 cards every card shows 44 px across and down, and its index with the suit mark.
					var narrow := 999.0
					var hidden := 0
					for i in hand.order.size():
						var shown := _shown(hand, i)
						narrow = minf(narrow, shown[0])
						hidden += 0 if shown[1] else 1
					if count <= 24:
						expect(narrow >= 43.5, "%s: every hand card shows at least 44 px to tap (%.1f)" % [label, narrow])
					expect(hidden == 0, "%s: the index and suit mark of every hand card are in sight (%d hidden)" % [label, hidden])
					if count == 6:
						var first: Rect2 = hand.node_of(hand.order[0]).get_global_rect()
						var second: Rect2 = hand.node_of(hand.order[1]).get_global_rect()
						var room: float = hand.size.x - 8.0 - 12.0
						var needed: float = maxf(0.0, (first.size.x * 6.0 - room) / 5.0)
						expect(first.size.x - (second.position.x - first.position.x) <= needed + 2.0, "%s: six cards overlap no more than they must (%d px, %d needed)" % [label, int(first.size.x - (second.position.x - first.position.x)), int(needed)])
					# The glasses: what each draws stays in its own control, inside the table's rim.
					for g: Control in main.stage.glasses:
						if not g.visible:
							continue
						var drawn: Rect2 = g.content_rect()
						expect(drawn.position.x >= -0.5 and drawn.end.x <= g.size.x + 0.5 and drawn.position.y >= -0.5 and drawn.end.y <= g.size.y + 0.5, "%s: berth %d's cards, glass, count and mark fit its place (%s in %s)" % [label, g.seat, drawn, g.size])
						var gr := g.get_global_rect()
						expect(gr.position.x >= table.global_position.x + 10.0 and gr.end.x <= table.global_position.x + table.size.x - 10.0, "%s: berth %d stands inside the rim" % [label, g.seat])
			# Four players, the attacker on the right: the sword is the widest thing a glass draws.
			main.qa_mode("table4")
			main.game["lead"] = 3
			main._show_now()
			for i in 3: await process_frame
			var right: Control = main.stage.glasses[2]
			expect(right.visible and right.role == "sword", "four players at %d px: the right-hand player attacks" % screen.x)
			var mt: Dictionary = right.metrics()
			var mark_end: float = right.global_position.x + float(mt["x"]) + float(mt["total"])
			expect(mark_end <= main.stage.table.global_position.x + main.stage.table.size.x - 10.0, "four players at %d px%s: the right-hand sword and count stay clear of the rim (%d of %d)" % [screen.x, ", larger text" if large else "", int(mark_end), int(main.stage.table.global_position.x + main.stage.table.size.x)])
			main.qa_reset(3)
			# The pages at this size: nothing wider than the screen.
			for key in ["ticket", "help", "punched"]:
				main.open_page(key)
				for i in 3: await process_frame
				var width: float = main.get_viewport().get_visible_rect().size.x
				var wide: Array = []
				for node in main.pages[key].find_children("*", "Control", true, false):
					var c := node as Control
					if c.is_visible_in_tree() and c.size.x > 0.0 and not (c is ScrollBar) and (c.get_global_rect().end.x > width + 1.0 or c.get_global_rect().position.x < -1.0):
						wide.append("%s %s" % [c.get_class(), c.name])
				expect(wide.is_empty(), "%s at %dx%d%s: nothing past the sides; %s" % [key, screen.x, screen.y, ", larger text" if large else "", ", ".join(wide.slice(0, 4))])
				main.pages[key].close()
	expect(tall_seen == 2, "both tall screens were measured")
	Display.set_large_text(false)
	Display.clear_saved()
	# Every change of the number of players on the Ticket, then a new deal: the glasses follow at once.
	root.size = Vector2i(375, 667)
	for from in [2, 3, 4]:
		for to in [2, 3, 4]:
			for trial in 3:
				main.qa_reset(100 + from * 10 + to + trial * 100)
				main.data["players"] = from
				main.deal_new()
				main.finish_playback()
				for i in 2: await process_frame
				main.open_page("ticket", main.stage.menu_btn)
				main.set_players(to)
				main.deal_new()
				main.finish_playback()
				# No frame is awaited here: the right glasses must be there as soon as the hand is shown.
				var showing := 0
				for g: Control in main.stage.glasses:
					showing += 1 if g.visible else 0
				expect(int(main.game["players"]) == to and showing == to - 1, "%d to %d players: %d glasses are shown (%d)" % [from, to, to - 1, showing])
				var slot: float = (main.stage.table.size.x - 24.0) / (to - 1)
				var first_g: Control = main.stage.glasses[0]
				expect(absf(first_g.get_global_rect().get_center().x - (main.stage.table.global_position.x + 12.0 + slot * 0.5)) <= 1.0, "%d to %d players: the first glass stands in the middle of its share" % [from, to])
	main.queue_free()
	await process_frame
	Save.clear()
	_done()
