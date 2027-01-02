extends "res://tests/base.gd"
## Nothing past the edge of the screen and nothing buried: a table far fuller than play makes
## it (16 loose cards, 3 builds, 4 in hand) at 320 x 568, 375 x 667, 414 x 896, the canvas an
## iPad gets from the window stretch (450 x 600) and a true 1024 x 1366, with Larger text off
## and on; every other screen and sheet at the same sizes.

const SIZES := [Vector2i(320, 568), Vector2i(375, 667), Vector2i(414, 896), Vector2i(450, 600), Vector2i(1024, 1366)]


func run() -> void:
	for size in SIZES:
		for large in [false, true]:
			var at := "%dx%d%s" % [size.x, size.y, " larger" if large else ""]
			fresh_save()
			await boot(size)
			app.frozen = true
			app.game.settings["coach"] = 3
			app.game.settings["large"] = large
			app.apply_settings()
			await crowded(at)
			await coached(at)
			await tour(func(name: String) -> void: on_screen("%s %s" % [at, name]))


func crowded(at: String) -> void:
	QaStates.crowd(app.game, 16, 3)
	app.show_play()
	await settle(5)
	var state: Dictionary = app.game.hand
	expect((state["table"] as Array).size() == 16 and (state["builds"] as Array).size() == 3, "%s: a crowded table" % at)
	on_screen("%s crowded table" % at)
	# In the order they are drawn, so that a later one lies on an earlier one.
	var things: Array = (find("Things") as Control).get_children().filter(func(node: Node) -> bool:
		return String(node.name).begins_with("Build_") or String(node.name).begins_with("Table_"))
	expect(things.size() == 19, "%s: nineteen things on the cloth (%d)" % [at, things.size()])
	var area: Rect2 = app.screen.geometry()["table"]
	var buried := PackedStringArray()
	for i in things.size():
		var thing := things[i] as Control
		expect(area.grow(1.0).encloses(Rect2(thing.position, thing.size)), "%s: %s stays on the cloth (%s in %s)" % [at, thing.name, thing.get_rect(), area])
		expect(thing.size.x >= 44 and thing.size.y >= 44, "%s: %s can be tapped" % [at, thing.name])
		# The strip with the index, and 44 px of height, must stay uncovered by later cards.
		var free := thing.size.y
		for j in range(i + 1, things.size()):
			var over := things[j] as Control
			if over.position.y > thing.position.y and over.position.x < thing.position.x + thing.size.x - 1.0 and over.position.x + over.size.x > thing.position.x + 1.0:
				free = minf(free, over.position.y - thing.position.y)
			if over.position.y <= thing.position.y and over.position.y + over.size.y > thing.position.y + 1.0:
				if over.position.x < thing.position.x + 24.0 and over.position.x + over.size.x > thing.position.x + 1.0:
					buried.append("%s under %s" % [thing.name, over.name])
		if free < 43.5:
			buried.append("%s shows only %.0f px" % [thing.name, free])
		# A build's owner tag is at its foot: nothing may lie over it.
		if String(thing.name).begins_with("Build_"):
			var tag := Rect2(thing.position + Vector2(0, thing.size.y - 20.0), Vector2(thing.size.x, 20.0))
			for j in range(i + 1, things.size()):
				if (things[j] as Control).get_rect().intersects(tag):
					buried.append("the owner tag of %s is under %s" % [thing.name, things[j].name])
	expect(buried.is_empty(), "%s: every card shows its index: %s" % [at, ", ".join(buried.slice(0, 4))])
	var hand: Array = state["hands"][0]
	var last := -1.0
	for c in hand:
		var view := find("Hand_%d" % c) as Control
		expect(view.position.x >= last, "%s: hand cards do not overlap" % at)
		last = view.position.x + view.size.x
		expect(view.size.x >= 52 and view.position.y + view.size.y <= app.screen.size.y, "%s: hand card %d is whole (%s)" % [at, c, view.get_rect()])
	var pile := find("MyPile") as Control
	expect(pile.position.x >= last - 0.5, "%s: the pile stands clear of the hand" % at)
	# With a card picked up, the move buttons sit below the hand.
	app.screen.pick(int(hand[0]))
	await settle(3)
	var places: Dictionary = app.screen.geometry()
	var keys: Rect2 = places["keys"]
	var above: Rect2 = places["above"]
	for i in app.screen.actions().size():
		var key := find("Act%d" % i) as Control
		var r := Rect2(key.get_global_rect().position - app.screen.global_position, key.size)
		expect(keys.grow(1.0).encloses(r) or above.grow(1.0).encloses(r),
			"%s: move button %d stays in the bar or the rows above the hand (%s)" % [at, i, r])
	on_screen("%s crowded table, card picked" % at)


## The lesson takes room from the table, never covers it.
func coached(at: String) -> void:
	app.game.settings["coach"] = 0
	app.deal(true, 8)
	await settle(5)
	var tag := find("CoachTag") as Control
	expect(tag != null, "%s: the lesson shows" % at)
	if tag == null:
		return
	for c in app.game.hand["table"]:
		var view := find("Table_%d" % c) as Control
		expect(not view.get_rect().intersects(tag.get_rect()), "%s: the lesson covers no table card" % at)
	app.game.settings["coach"] = 3


## Buttons and words inside the screen. Inside a scrolling page only the sides count.
func on_screen(label: String) -> void:
	var view := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1.0)
	var bad := PackedStringArray()
	var list: Array = visible_buttons()
	for entry in worded():
		list.append(entry[0])
	for node in list:
		var c := node as Control
		if app.overlay != null and not app.overlay.is_ancestor_of(c):
			continue
		var r := c.get_global_rect()
		var scrolled := false
		var up := c.get_parent()
		while up != null and up != app:
			scrolled = scrolled or up is ScrollContainer
			up = up.get_parent()
		var inside := r.position.x >= view.position.x and r.end.x <= view.end.x
		if not scrolled:
			inside = view.encloses(r)
		if not inside:
			bad.append("%s '%s' %s" % [c.name, str(c.get("text")).left(20), r])
	expect(bad.is_empty(), "%s: %s" % [label, "; ".join(bad.slice(0, 3))])
