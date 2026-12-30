extends SceneTree
## The hint on the real scene: it marks and explains, moves nothing, goes away when the dice
## change, and can be used at every point of a game. Also: at 375x667 the whole Classic card is on
## the first screen, and the review request waits for a finished game.
const R = preload("res://scripts/rules.gd")
const SAVE := "user://playtest_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _clear() -> void:
	for p in [SAVE, "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _marked(g: Node) -> int:
	var out := 0
	for i in 5:
		out |= int(g.tray.marks[i].visible) << i
	return out


func _framed(g: Node) -> Array:
	return g.card_view.frames.keys().filter(func(b: String) -> bool: return g.card_view.frames[b].visible)


## Follows the hint through a whole game and checks each step.
func _follow(g: Node, m: int, style: int, seed_no: int) -> int:
	g.start_game(m, style, seed_no)
	expect(g.hint_key.disabled, "no hint before a roll")
	g.hint()
	expect(g.advice.is_empty(), "asking early does nothing")
	var steps := 0
	while not g.is_over() and steps < 200:
		steps += 1
		var frames := 0
		while g.maren_on and frames < 900:
			expect(g.hint_key.disabled, "no hint in Maren's turn")
			await process_frame
			frames += 1
		if g.is_over():
			break
		g.roll()
		for again in 3:
			var was := JSON.stringify(g.snapshot())
			g.hint()
			expect(JSON.stringify(g.snapshot()) == was, "a hint moves nothing")
			expect(g.why_text() != "", "a hint has a reason")
			var keep: int = g.advice["keep"]
			if keep == 31:
				expect(_framed(g) == [g.advice["box"]] and _marked(g) == 0, "one box is framed")
				expect(R.legal(style, g.advice["box"], g.dice, g.cards[g.turn]), "and it may be taken")
				g.score_box(g.advice["box"], true)
				break
			expect(_marked(g) == keep and _framed(g).is_empty(), "the marked dice are the hint's")
			for i in 5:
				if ((keep >> i) & 1) != ((g.held >> i) & 1):
					g.toggle_hold(i)
			expect(_marked(g) == keep, "the marks stay while dice are chosen")
			g.roll()
			expect(g.advice.is_empty() and _marked(g) == 0, "a roll clears the hint")
	expect(g.is_over(), "the hint plays a game to its end")
	return g.total_of(0)


func _run() -> void:
	_clear()
	root.size = Vector2i(375, 667)
	var g: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	await _settle(5)
	expect(g.review.completions() == 0, "no finished game yet")
	var sums := [0, 0]
	for style in 2:
		for s in 6:
			sums[style] += await _follow(g, 0, style, 100 + s)
	print("following the hint: Classic %.0f, Nordic %.0f on average (6 games each)" % [sums[0] / 6.0, sums[1] / 6.0])
	await _follow(g, 1, 0, 7)
	await _follow(g, 2, 1, 8)
	expect(g.review.completions() == g.games and g.games == 14, "every finished game counts once for the review pause (%d, %d)" % [g.review.completions(), g.games])

	g.sheets.close_all()
	g.qa_mode("hint")
	await _settle(4)
	expect(g.page.get_combined_minimum_size().y + 6.0 <= g.scroll.size.y + 0.5, "at 375x667 the whole Classic card is on the screen (%d of %d)" % [int(g.page.get_combined_minimum_size().y) + 6, int(g.scroll.size.y)])
	g.qa_mode("two")
	await _settle(4)
	expect(g.page.get_combined_minimum_size().y + 6.0 <= g.scroll.size.y + 0.5, "also with two players")
	g.queue_free()
	await _settle(2)
	_clear()
	print("test_hint checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
