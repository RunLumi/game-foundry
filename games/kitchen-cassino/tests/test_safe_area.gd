extends "res://tests/base.gd"
## The safe-area arithmetic for real phones, and that every screen and sheet sits inside the
## area the helper insets while the oilcloth reaches the edges.

const SafeArea = preload("res://scripts/kit/safe_area.gd")


func near(a: float, b: float) -> bool:
	return absf(a - b) < 0.6


func run() -> void:
	var scale := 1206.0 / 414.0
	var vis := Vector2(414.0, 2622.0 / scale)
	var i: Dictionary = SafeArea.compute(Rect2(0, 186, 1206, 2622 - 186 - 102), Vector2.ZERO, Vector2(scale, scale), vis)
	expect(near(i["top"], 63.85) and near(i["bottom"], 35.01), "Dynamic Island and home indicator insets (%s)" % [i])
	var se := 750.0 / 414.0
	var j: Dictionary = SafeArea.compute(Rect2(0, 0, 750, 1334), Vector2.ZERO, Vector2(se, se), Vector2(414, 1334 / se))
	expect(near(j["top"], 0.0) and near(j["bottom"], 0.0), "a home-button phone has no insets")

	fresh_save()
	await boot()
	expect(FileAccess.get_file_as_string("res://scripts/main.gd").contains("SafeArea.attach(stage)"), "main.gd insets its stage")
	expect(app.screen.get_parent() == app.stage, "the screen is inside the stage")
	app.open_drawer()
	await settle(3)
	expect(app.overlay.get_parent() == app.stage, "so is the drawer")
	app.close_overlay()
	app.deal(true, 3)
	await settle(3)
	app.open_recipe(0)
	await settle(3)
	expect(app.screen.get_parent() == app.stage and app.overlay.get_parent() == app.stage, "and the hand and the recipe card")
	app.close_overlay()
	# A notch and a home indicator: the screens lay themselves out again inside what is left.
	app.stage.offset_top = 59.0
	app.stage.offset_bottom = -34.0
	await settle(5)
	for b in visible_buttons():
		var r: Rect2 = (b as Control).get_global_rect()
		expect(r.position.y >= 59.0 - 13.0 and r.end.y <= PHONE.y - 34.0 + 0.5, "%s stays clear of the notch and the home bar (%s)" % [b.name, r])
	var cloth := app.get_child(0) as Control
	expect(cloth.size == Vector2(PHONE), "the cloth still covers the whole screen (%s)" % cloth.size)
