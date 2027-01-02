extends "res://tests/harness.gd"
## Thousands of touches all over the window, on phones of several sizes, with and without
## Larger text: nothing breaks, nothing is lost and the game is never left without a way on.

const SIZES := [Vector2i(320, 568), Vector2i(375, 667), Vector2i(390, 844), Vector2i(414, 896), Vector2i(430, 932), Vector2i(768, 1024)]
const TAPS := 260


func run() -> void:
	label = "ui_sweep"
	watchdog_s = 420.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270102
	var moves := 0
	for size in SIZES:
		for large in [false, true]:
			fresh()
			Display.set_large_text(large)
			var main := await launch(size)
			main.quit_app = func() -> void: pass
			var telemetry := root.get_node_or_null("/root/FoundryTelemetry")
			if telemetry != null:
				telemetry.open_url = func(_url: String) -> void: pass
			for i in TAPS:
				var pick := rng.randf()
				if pick < 0.55 and main.screen == "play" and main.sheet == null:
					var cell := Vector2i(rng.randi_range(0, main.tray_columns() - 1), rng.randi_range(0, main.tray_rows() - 1))
					await tap_cell(main, cell)
				elif pick < 0.6:
					main.go_back()
					await settle(1)
				else:
					await click(Vector2(rng.randf() * size.x, rng.randf() * size.y))
				moves += main.state.history.size()
				expect(main.state.has_tray(), "there is always a tray")
				expect(Rules.pieces(main.state.board) <= Rules.pieces(main.state.start), "pieces only leave")
				if main.sheet == null and main.screen == "play" and main.state.over():
					main.open_sheet("end")
					await settle(1)
			await drop(main)
	expect(moves > 100, "the sweep did play (%d)" % moves)
