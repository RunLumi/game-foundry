extends "res://tests/base.gd"
## Nothing written is under 16 px on any screen, the body is 18, and "Larger text" makes it
## a fifth larger.


func run() -> void:
	var slip := {}
	for large in [false, true]:
		fresh_save()
		await boot()
		app.game.settings["large"] = large
		app.apply_settings()
		var counted := [0]
		await tour(func(name: String) -> void:
			for entry in worded():
				var c: Control = entry[0]
				var px := c.get_theme_font_size("font_size")
				counted[0] += 1
				expect(px >= 16, "%s: '%s' is %d px" % [name, String(entry[1]).left(30), px])
			if name == "a line on the slip":
				slip[large] = (find("SlipLine") as Label).get_theme_font_size("font_size"))
		expect(counted[0] > 150, "the tour reads the screens (%d texts)" % counted[0])
	expect(slip.get(false) == 18, "body text is 18 px (%s)" % [slip.get(false)])
	expect(slip.get(true) == 22, "and a fifth larger with Larger text (%s)" % [slip.get(true)])
	# The switch in the drawer is what sets it.
	fresh_save()
	await boot()
	app.open_drawer()
	await settle(4)
	var before := (find("Opt_large").find_child("Words", true, false) as Label).get_theme_font_size("font_size")
	await press("Opt_large")
	await settle(4)
	var after := (find("Opt_large").find_child("Words", true, false) as Label).get_theme_font_size("font_size")
	expect(app.game.settings["large"] and after == int(round(before * 1.2)), "the switch enlarges the text at once (%d to %d)" % [before, after])
	await press("Opt_large")
	expect(not app.game.settings["large"], "and back")
