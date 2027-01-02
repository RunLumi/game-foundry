extends "res://tests/harness.gd"
## The legal links and what the game says about itself: the privacy policy and the terms are
## two taps from the play screen (slate, settings), each a full touch target, each opening
## exactly the runlumi.app page; there is one Privacy policy button, not two; the footer says
## what the game does and does not do; nothing on any screen claims that no data is collected.
const Chalk = preload("res://scripts/chalk.gd")

var opened: Array = []


func run() -> void:
	label = "menu links"
	fresh()
	var main: Node = await launch()
	main.open_url = func(url: String) -> void: opened.append(url)
	expect(Chalk.PRIVACY_URL == "https://runlumi.app/games/privacy/" and Chalk.TERMS_URL == "https://runlumi.app/games/terms/", "the two addresses are the runlumi.app pages")
	main.table.home_btn.pressed.emit()
	await settle()
	expect(main.slate.visible and main.slate.kind == "home", "one tap: the slate")
	var to_settings := main.slate.page.find_child("SettingsButton", true, false) as Button
	expect(to_settings != null and to_settings.is_visible_in_tree(), "the slate has a Settings button")
	to_settings.pressed.emit()
	await settle()
	expect(main.slate.kind == "settings", "two taps: the settings")
	var privacy := main.slate.page.find_child("PrivacyButton", true, false) as Button
	var terms := main.slate.page.find_child("TermsButton", true, false) as Button
	for pair in [[privacy, Chalk.PRIVACY_URL, "Privacy policy"], [terms, Chalk.TERMS_URL, "Terms of Service"]]:
		var b: Button = pair[0]
		expect(b != null and b.is_visible_in_tree() and not b.disabled, "%s is in the settings" % pair[2])
		if b == null:
			continue
		expect(b.text == pair[2], "it says %s" % pair[2])
		expect(b.size.y >= 44.0 and b.size.x >= 44.0, "%s is a full touch target" % pair[2])
		opened.clear()
		b.pressed.emit()
		expect(opened == [pair[1]], "%s opens %s (%s)" % [pair[2], pair[1], str(opened)])
	await settle(3)
	expect(root.find_children("PrivacyButton", "BaseButton", true, false).size() == 1, "there is one Privacy policy button, not two")
	var t := root.get_node("/root/FoundryTelemetry")
	expect(t.available() or main.slate.page.find_child("TelemetryShareToggle", true, false) == null, "without the settings file the statistics switch is not shown")
	# The footer says that statistics are sent only in a build that sends them (one that carries
	# the statistics settings file); every other build says only what is true of it.
	var sends: bool = t.available()
	expect(main.slate.sends_statistics() == sends, "the slate asks the statistics kit whether this build sends anything")
	for screen in ["home", "settings"]:
		await visit(main, screen)
		var footer := main.slate.page.find_child("Footer", true, false) as Label
		expect(footer != null and footer.text.begins_with("No ads, no account. Plays offline."), "%s: the slate says what the game does and does not do" % screen)
		if footer == null:
			continue
		expect(footer.text.contains("usage statistics") == sends, "%s: it speaks of usage statistics exactly when this build sends them (sends: %s): %s" % [screen, str(sends), footer.text])
		for node in main.slate.page.find_children("*", "Label", true, false):
			if node != footer:
				expect(sends or not (node as Label).text.to_lower().contains("sends anonymous"), "%s: no other line claims statistics are sent: %s" % [screen, (node as Label).text])
	# Both sentences exist in the language table, so a build with the settings file has its line.
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/en.json"))
	for line in ["No ads, no account. Plays offline.", "No ads, no account. Plays offline. Sends anonymous usage statistics (you can switch this off)."]:
		expect(table.has(line), "the language table holds: %s" % line)
	expect(main.slate.footer_text(true).contains("Sends anonymous usage statistics (you can switch this off).") and not main.slate.footer_text(false).contains("statistics"),
		"a build that sends statistics says so and how to stop it; a build that does not says nothing of the kind")
	for screen2: String in SCREENS:
		await visit(main, screen2)
		for node in shown(main):
			var text := str(node.get("text")).to_lower() if node.get("text") != null else ""
			for claim in ["no data collected", "no analytics", "no network", "no tracking", "nothing leaves", "fair", "proved", "proven", "guarantee"]:
				expect(not text.contains(claim), "%s: nothing on screen claims '%s' (%s)" % [screen2, claim, text.left(50)])
	# The switches in the settings do what they say.
	await visit(main, "settings")
	for pair2 in [["SingleTapSwitch", "single_tap"], ["ReduceMotionSwitch", "reduce_motion"], ["FourColourSwitch", "four_colour"]]:
		var sw := main.slate.page.find_child(pair2[0], true, false) as Button
		expect(sw != null and sw.toggle_mode, "%s is a switch" % pair2[0])
		var was: bool = main.settings[pair2[1]]
		sw.button_pressed = not was
		await settle(2)
		expect(main.settings[pair2[1]] == (not was), "%s changes the setting" % pair2[0])
	expect(main.table.single_tap and main.table.reduce_motion and main.table.four_colour, "and the table follows")
	var big := main.slate.page.find_child("LargeTextSwitch", true, false) as Button
	big.button_pressed = true
	await settle(3)
	expect(Display.large_text and main.table.status.get_theme_font_size("font_size") > 18, "Larger text makes the table's note larger")
	big = main.slate.page.find_child("LargeTextSwitch", true, false) as Button
	big.button_pressed = false
	for name in ["SoundSwitch", "VibrationSwitch", "HighContrastSwitch", "LanguageButton"]:
		expect(main.slate.page.find_child(name, true, false) != null, "%s is in the settings" % name)
	var sound := main.slate.page.find_child("SoundSwitch", true, false) as Button
	sound.button_pressed = false
	expect(not Feedback.sound_on, "Sound off is off")
	sound.button_pressed = true
	# The level, by name, on the slate.
	await visit(main, "home")
	var franz := main.slate.page.find_child("Level2", true, false) as Button
	expect(franz != null and franz.text.begins_with("Franz"), "the computer players are offered by name")
	var sitting: String = main.table.name_them.text
	franz.pressed.emit()
	await settle()
	expect(int(main.settings["level"]) == 2 and main.bout.level == 1 and main.table.name_them.text == sitting and sitting == "Resi",
		"choosing Franz in the middle of a hand leaves Resi at the table for that hand")
	var later := main.slate.page.find_child("LevelNote", true, false) as Label
	expect(later != null and later.text == "Franz sits down with the next deal.", "and the slate says when Franz sits down: %s" % (later.text if later != null else "nothing"))
	expect((main.slate.page.find_child("Level2", true, false) as Button).button_pressed, "the chosen player is the one marked")
	var count := main.slate.page.find_child("CountSwitch", true, false) as Button
	expect(count != null and count.button_pressed, "Count my points for me is on at first")
	await quit_scene(main)
	fresh()
