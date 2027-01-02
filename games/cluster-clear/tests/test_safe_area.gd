extends "res://tests/harness.gd"
## Notch and home indicator: the content is inset, the beach stays full-bleed.

const SafeArea = preload("res://scripts/kit/safe_area.gd")


func run() -> void:
	label = "safe_area"
	var i := SafeArea.compute(Rect2(0, 141, 1170, 2289), Vector2.ZERO, Vector2(3.12, 3.12), Vector2(375, 812))
	expect(i["top"] > 44.0 and i["bottom"] > 30.0 and i["left"] == 0.0 and i["right"] == 0.0, "iPhone insets %s" % str(i))
	var none := SafeArea.compute(Rect2(), Vector2.ZERO, Vector2.ONE, Vector2(375, 667))
	expect(none["top"] == 0.0 and none["bottom"] == 0.0, "no safe area, no inset")
	fresh()
	var main := await launch()
	var frame: Control = main.get_node("Frame")
	frame.offset_top = 47.0
	frame.offset_bottom = -34.0
	await settle(4)
	var window := Vector2(root.get_visible_rect().size)
	for node_name in ["ShoreButton", "HelpButton", "WayButton", "TakeBackButton", "Tray"]:
		var control := find(main, node_name)
		var rect := control.get_global_rect()
		expect(rect.position.y >= 47.0 and rect.end.y <= window.y - 34.0, "%s stays inside %s" % [node_name, str(rect)])
	expect(main.get_node("Beach").get_global_rect().size == window, "the beach fills the window")
	main.open_sheet("settings")
	await settle(3)
	var card := find(main.sheet, "Card")
	expect(card.get_global_rect().position.y >= 47.0, "a sheet stays below the notch")
	await drop(main)
