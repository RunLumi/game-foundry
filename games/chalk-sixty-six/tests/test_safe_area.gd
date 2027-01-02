extends "res://tests/harness.gd"
## The safe area: the kit's inset arithmetic for real phone shapes, and that this game keeps
## everything a player reads or touches inside the inset frame while the wood runs to the edge.
const SafeArea = preload("res://scripts/kit/safe_area.gd")


func near(a: float, b: float) -> bool:
	return absf(a - b) < 0.6


func run() -> void:
	label = "safe area"
	# iPhone 17 Pro portrait: 1206x2622 px, safe area 62 pt top / 34 pt bottom at 3x.
	var scale := 1206.0 / 414.0
	var vis := Vector2(414.0, 2622.0 / scale)
	var i: Dictionary = SafeArea.compute(Rect2(0, 186, 1206, 2622 - 186 - 102), Vector2.ZERO, Vector2(scale, scale), vis)
	expect(near(i["top"], 63.85), "Dynamic Island top inset in canvas units, got %s" % i["top"])
	expect(near(i["bottom"], 35.01), "home indicator bottom inset, got %s" % i["bottom"])
	expect(near(i["left"], 0.0) and near(i["right"], 0.0), "no side insets in portrait")
	var se := 750.0 / 414.0
	var j: Dictionary = SafeArea.compute(Rect2(0, 0, 750, 1334), Vector2.ZERO, Vector2(se, se), Vector2(414, 1334 / se))
	expect(near(j["top"], 0.0) and near(j["bottom"], 0.0), "a phone with a home button has no insets")
	var k: Dictionary = SafeArea.compute(Rect2(0, 100, 1000, 1800), Vector2(0, 150), Vector2(2, 2), Vector2(500, 850))
	expect(near(k["top"], 0.0) and near(k["bottom"], 0.0), "letterbox bars cover the unsafe area")
	var z: Dictionary = SafeArea.compute(Rect2(), Vector2.ZERO, Vector2.ONE, Vector2(414, 896))
	expect(near(z["top"], 0.0), "an empty safe rect yields zero")
	var src := FileAccess.get_file_as_string("res://scripts/main.gd")
	expect(src.contains("SafeArea.attach(frame)"), "main.gd insets its frame with the kit")
	# With a notch and a home indicator: every screen stays inside the frame.
	fresh()
	var main: Node = await launch(Vector2i(390, 844))
	var frame: Control = main.frame
	expect(frame.anchor_right == 1.0 and frame.anchor_bottom == 1.0, "the frame spans the window before insets")
	frame.offset_top = 59.0
	frame.offset_bottom = -34.0
	frame.offset_left = 0.0
	frame.offset_right = 0.0
	await settle(3)
	var safe := frame.get_global_rect()
	expect(near(safe.position.y, 59.0) and near(safe.size.y, canvas(main).y - 93.0), "the frame is inset by 59 and 34")
	var wood := main.get_node("Wood") as Control
	expect(wood.get_global_rect().size.y >= canvas(main).y - 0.5, "the wood still runs to the edges of the screen")
	for screen: String in SCREENS:
		await visit(main, screen)
		var out: Array[String] = []
		for node in shown(main):
			var c := node as Control
			if c == wood or c == main or c.size.x <= 0.0 or c.size.y <= 0.0 or inside_scroll(c) or c is ScrollBar:
				continue
			var r := c.get_global_rect()
			if c.rotation != 0.0:
				continue  # rotated cards are checked by their corners in test_card_deck
			if r.position.y < safe.position.y - 0.5 or r.end.y > safe.end.y + 0.5:
				out.append("%s %d..%d" % [describe(c), int(r.position.y), int(r.end.y)])
		expect(out.is_empty(), "%s: everything stays between the notch and the home indicator; outside: %s" % [screen, ", ".join(out.slice(0, 4))])
	await quit_scene(main)
	fresh()
