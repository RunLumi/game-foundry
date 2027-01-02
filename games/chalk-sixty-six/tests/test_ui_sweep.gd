extends "res://tests/harness.gd"
## Layout, touch targets and robustness on the real scene (QA checklist U3, U5, F2, T3):
##   - at 375x667, 414x896, 430x932, a tablet upright and on its side, and a phone on its side,
##     with Larger text off and on, on the table, the slate and the help sheet, nothing sticks
##     out past the right edge and nothing scrolls sideways;
##   - every visible, enabled button is at least 44 x 44;
##   - 3,000 random taps on whatever buttons are showing (cards, chips, switches, languages,
##     the slate's pages; one tap in ten doubled) leave the game running and the save readable,
##     and a fresh scene then loads that save and is playable.
const MIN_PT := 44.0
const SIZES := [Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932), Vector2i(1024, 1366), Vector2i(1366, 1024), Vector2i(844, 390)]
const FUZZ_TAPS := 3000
const Bout = preload("res://scripts/bout.gd")


func run() -> void:
	label = "ui sweep"
	watchdog_s = 420.0
	expect(watchdog_left() > 400.0, "the 420 s this test asks for are the watchdog's time (%.0f s left)" % watchdog_left())
	fresh()
	var main: Node = await launch()
	for large in [false, true]:
		Display.set_large_text(large)
		Display.apply(main)
		for size: Vector2i in SIZES:
			root.size = size
			await settle(3)
			for screen in ["mid", "home", "result", "settings", "pack", "help"]:
				await visit(main, screen)
				var width := canvas(main).x
				var out: Array[String] = []
				for node in shown(main):
					var c := node as Control
					if c.size.x <= 0.0 or c is ScrollBar:
						continue
					if c.get_global_rect().end.x > width + 1.0 and c.rotation == 0.0:
						out.append("%s ends at %d" % [describe(c), int(c.get_global_rect().end.x)])
				var hbar := false
				for sc in main.find_children("*", "ScrollContainer", true, false):
					hbar = hbar or ((sc as ScrollContainer).is_visible_in_tree() and (sc as ScrollContainer).get_h_scroll_bar().visible)
				var tag := "%dx%d%s, %s" % [size.x, size.y, " larger text" if large else "", screen]
				expect(out.is_empty(), "%s: nothing past the right edge; %s" % [tag, ", ".join(out.slice(0, 4))])
				expect(not hbar, "%s: no horizontal scrolling" % tag)
				var small: Array[String] = []
				for b: BaseButton in pressable(main):
					if b.size.x + 0.5 < MIN_PT or b.size.y + 0.5 < MIN_PT:
						small.append("%s %dx%d" % [describe(b), int(b.size.x), int(b.size.y)])
				expect(small.is_empty(), "%s: buttons are at least 44x44; small: %s" % [tag, ", ".join(small.slice(0, 4))])
	Display.set_large_text(false)
	Display.apply(main)
	root.size = Vector2i(390, 844)
	await quit_scene(main)

	# Random taps from a first launch.
	fresh()
	main = await launch()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270102
	var taps := 0
	var hands_seen := {}
	var screens_seen := {}
	while taps < FUZZ_TAPS:
		var buttons := pressable(main)
		if buttons.is_empty():
			break
		var b: BaseButton = buttons[rng.randi_range(0, buttons.size() - 1)]
		for r in (2 if rng.randf() < 0.1 else 1):
			if is_instance_valid(b) and b.is_inside_tree() and not b.disabled:
				if b.toggle_mode:
					b.button_pressed = not b.button_pressed
					b.pressed.emit()
				else:
					b.pressed.emit()
				taps += 1
		if main.bout.has_hand():
			hands_seen[str(main.bout.hand["seed"])] = true
		screens_seen[main.slate.kind if main.slate.visible else ("help" if main.rule_card.visible else "table")] = true
		if taps % 40 == 0:
			main.table.flush()
			await process_frame
	expect(taps >= FUZZ_TAPS, "random taps ran (%d)" % taps)
	expect(is_instance_valid(main) and main.is_inside_tree(), "the scene survives %d random taps" % taps)
	expect(hands_seen.size() >= 3, "the taps played through several hands (%d)" % hands_seen.size())
	for want in ["table", "home", "result", "settings", "languages", "pack", "tally", "help"]:
		expect(screens_seen.has(want), "the taps reached the screen \"%s\"" % want)
	main.save()
	var read: Dictionary = Ledger.read(Bout.accepts)
	expect(Ledger.last_load == "loaded", "the save written during the taps reads back whole (%s)" % Ledger.last_load)
	expect(read["hand"] == main.data["hand"] and read["match"] == main.data["match"], "and holds the hand and the Bummerl on the table")
	await quit_scene(main)
	TranslationServer.set_locale("en")
	var again: Node = await launch()
	expect(pressable(again).size() > 0, "a fresh scene loads the saved game and is playable")
	expect(again.bout.has_game() or again.bout.has_hand() or again.slate.visible, "with a game or the slate to go on from")
	await quit_scene(again)
	fresh()
