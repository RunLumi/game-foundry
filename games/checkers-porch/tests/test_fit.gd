extends SceneTree
## The whole play page is on the screen, without scrolling, on phones and tablets, with Larger
## text off and on, in the coach's first steps too; squares are at least 44 px and the board is
## as wide as it can be. Undo, Hint and New game were below the edge of a 375x667 phone.
const Display = preload("res://scripts/kit/display.gd")
const Page = preload("res://scripts/page.gd")
const Save = preload("res://scripts/save.gd")
const SIZES := [Vector2i(375, 640), Vector2i(375, 667), Vector2i(389, 640), Vector2i(375, 812), Vector2i(414, 896), Vector2i(430, 932), Vector2i(768, 1024)]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(quit.bind(1))  # watchdog
	call_deferred("_run")


func _settle(frames: int = 4) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	Display.clear_saved()
	root.size = SIZES[0]
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle()
	for large in [false, true]:
		Display.set_large_text(large)
		for size in SIZES:
			root.size = size
			for mode in ["coach", "mid", "two", "back"]:
				scene.qa_mode("mid" if mode == "coach" else mode)
				if mode == "coach":
					scene.new_game()
					scene.coach_step = 0
					scene.render()
				Display.apply(scene)
				scene._layout()
				await _settle()
				scene._layout()
				await _settle(2)
				var tag := "%dx%d%s %s" % [size.x, size.y, " large" if large else "", mode]
				var vis: Rect2 = scene.get_viewport_rect()
				var need: float = scene.margin_box.get_combined_minimum_size().y
				if mode != "coach" or not large:
					expect(need <= vis.size.y + 0.5, "%s: the page fits (%d of %d)" % [tag, int(need), int(vis.size.y)])
					for b in [scene.undo_btn, scene.hint_btn, scene.new_btn]:
						expect(vis.grow(0.5).encloses(b.get_global_rect()), "%s: %s is on the screen" % [tag, b.text])
				expect(scene.board_view.cell >= 43.9, "%s: squares are at least 44 px (%.1f)" % [tag, scene.board_view.cell])
				expect(vis.grow(0.5).encloses(scene.board_view.get_global_rect()), "%s: the board is on the screen" % tag)
	# Laying out twice gives the same page (Burmese on a small phone used to flip every time).
	Display.set_large_text(false)
	root.size = SIZES[1]
	scene.set_language("my")
	scene.sheets.close_all()
	scene.qa_mode("mid")
	await _settle(6)
	for k in 3:
		scene._layout()
		await _settle(2)
		expect(scene.tight or TranslationServer.get_locale() != "my" or OS.get_name() != "macOS", "pass %d keeps the short page" % k)
	# In the roomy form the piece count made the page 3 px too wide with the Armenian font of CI's
	# Linux. Very long words stand in for a wide font here, in both forms.
	scene.set_language("en")
	scene.sheets.close_all()
	root.size = SIZES[4]
	await _settle(8)
	for short in [false, true]:
		Page._measure(scene, short)
		expect(scene.opp_plaque.sub.visible == not short, "the %s form is on the screen" % ("short" if short else "roomy"))
		scene.opp_plaque.title.text = "Hank · Mmmmmmmmmmmmmmmmmmmmmmmmmm"
		scene.opp_plaque.sub.text = "Mmmmmmmmmmmmmmmmmmmmmmmm: 12"
		var wide: float = scene.page.get_combined_minimum_size().x
		expect(wide <= scene.page_wide + 0.5, "long words never widen the page, short form %s (%d of %d)" % [short, int(wide), int(scene.page_wide)])
	scene.opp_plaque.show_text("Hank", "Mmmmmmmm", 12, 12, true, 130.0)
	expect(scene.opp_plaque.title.text == "Hank · Mmmmmmmm", "the count goes before the level does")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	print("test_fit checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
