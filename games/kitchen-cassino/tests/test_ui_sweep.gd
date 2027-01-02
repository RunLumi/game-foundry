extends "res://tests/base.gd"
## 3,000 random taps on whatever can be tapped, at six canvas sizes, with Larger text off and
## on: no engine error, nothing past the sides, every button at least 44 px, and the saved
## game still loads afterwards.

const SIZES := [Vector2i(320, 568), Vector2i(375, 667), Vector2i(414, 896), Vector2i(450, 600),
	Vector2i(768, 1024), Vector2i(1024, 1366)]
const TAPS := 3000
const MIN_PT := 44.0

var rng := RandomNumberGenerator.new()


func watchdog_seconds() -> float:
	return 600.0


func run() -> void:
	rng.seed = 20270102
	var visited := {}
	var tapped := 0
	for i in SIZES.size():
		for large in [false, true]:
			fresh_save()
			await boot(SIZES[i])
			app.game.settings["large"] = large
			app.game.settings["to_11"] = true
			app.apply_settings()
			app.screen.rebuild()
			await settle(2)
			var bad := {}
			var share := TAPS / (SIZES.size() * 2)
			for n in share:
				# Deals come from the system's random source, so whether random taps finish a hand
				# differs between runs. Part way through, each size is handed a finished hand.
				if n == share * 2 / 3:
					app.close_overlay()
					QaStates._finished_hand(app.game, 1)
					app.show_receipt()
					await settle(3)
					measure(bad)
				elif n == share * 5 / 6:
					app.close_overlay()
					if app.game.hand_over():
						app.show_pack()
						await settle(3)
						measure(bad)
				var buttons := visible_buttons()
				if app.overlay != null:
					buttons = buttons.filter(func(b: Node) -> bool: return app.overlay.is_ancestor_of(b))
				elif app.screen_name == "home" and app.screen.asking >= 0:
					buttons = buttons.filter(func(b: Node) -> bool: return app.screen.note.is_ancestor_of(b))
				# The screen the tap is made on counts: a tap may leave it at once.
				visited[app.screen_name if app.overlay == null else String(app.overlay.name)] = true
				if buttons.is_empty() or rng.randf() < 0.04:
					app.go_back() if app.screen_name != "home" or app.overlay != null else app.pick_up()
				else:
					var b: BaseButton = buttons[rng.randi() % buttons.size()]
					# Lean on the cards and move buttons, so that hands are played to the end.
					if app.screen_name == "play" and app.overlay == null and rng.randf() < 0.8:
						var play := buttons.filter(func(x: Node) -> bool: return String(x.name).begins_with("Act") or String(x.name).begins_with("Hand_"))
						if not play.is_empty():
							b = play[rng.randi() % play.size()]
							var keys := play.filter(func(x: Node) -> bool: return String(x.name).begins_with("Act"))
							if not keys.is_empty() and rng.randf() < 0.6:
								b = keys[0]
					if b.toggle_mode:
						b.button_pressed = not b.button_pressed
					elif not (b is OptionButton):
						b.pressed.emit()
				tapped += 1
				await process_frame
				visited[app.screen_name if app.overlay == null else String(app.overlay.name)] = true
				if n % 12 == 5:
					await settle(2)
					measure(bad)
			await settle(3)
			measure(bad)
			expect(bad.is_empty(), "%s%s: %s" % [SIZES[i], " larger" if large else "", "; ".join(bad.keys().slice(0, 4))])
			var kept := str(app.game.hand.get("log", []))
			await boot(SIZES[i])
			expect(str(app.game.hand.get("log", [])) == kept, "%s: the saved hand loads again after the taps" % [SIZES[i]])
	print("taps=%d places=%s" % [tapped, visited.keys()])
	expect(tapped >= TAPS, "%d taps were made" % tapped)
	for place in ["home", "play", "receipt", "pack", "pad", "RecipeCard", "Drawer"]:
		expect(visited.has(place), "the taps reached %s" % place)


## Notes every button that is too small or past the sides, and every label past the sides.
func measure(bad: Dictionary) -> void:
	var wide := float(root.size.x)
	for b in visible_buttons():
		var c := b as Control
		if c.size.x < MIN_PT - 0.5 or c.size.y < MIN_PT - 0.5:
			bad["%s on %s is %dx%d" % [c.name, app.screen_name, c.size.x, c.size.y]] = true
		var r := c.get_global_rect()
		if r.position.x < -0.5 or r.end.x > wide + 0.5:
			bad["%s on %s sticks out (%.0f..%.0f)" % [c.name, app.screen_name, r.position.x, r.end.x]] = true
	for entry in worded():
		var r: Rect2 = (entry[0] as Control).get_global_rect()
		if r.position.x < -1.0 or r.end.x > wide + 1.0:
			bad["'%s' on %s runs off (%.0f..%.0f)" % [String(entry[1]).left(20), app.screen_name, r.position.x, r.end.x]] = true
