extends "res://tests/base.gd"
## Every text pair of the palette, and every visible word on every screen, reaches 4.5:1
## (large text 3:1) against what it lies on.


func run() -> void:
	for pair in Tokens.PAIRS:
		var ratio := Display.ratio(pair[0], pair[1])
		expect(ratio >= pair[2], "%s on %s is %.2f:1" % [pair[0].to_html(false), pair[1].to_html(false), ratio])
	fresh_save()
	for large in [false, true]:
		fresh_save()
		await boot()
		app.game.settings["large"] = large
		app.apply_settings()
		await tour(func(name: String) -> void:
			var low: Array = Display.contrast_failures(app, 4.5, 3.0)
			expect(low.is_empty(), "%s%s: %s" % [name, " (larger text)" if large else "", ", ".join(low.slice(0, 4))]))
