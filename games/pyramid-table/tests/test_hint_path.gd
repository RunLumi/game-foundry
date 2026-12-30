extends SceneTree
## Hints that know the way, on the real scene: playing only hints wins every deal in WON_DEALS and
## the first 40 listed winnable deals; every hint is legal and sure; the kept hint line replays to a
## win; undo, restart and a new deal clear it; playing the hinted move moves it along; a stuck table
## lights no card; and a search spread over frames gives the same first move as an instant one.
const R = preload("res://scripts/rules.gd")
const Winnable = preload("res://scripts/winnable_deals.gd")
const SAVE := "user://pyramid_v1.json"
const WON_DEALS := [2, 3, 4, 5, 6, 8, 9]
const WATCHDOG_S := 55.0
const MAX_STEPS := 200
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(WATCHDOG_S).timeout.connect(func() -> void:
		push_error("FAIL: hint path watchdog")
		_clean()
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _spawn(instant: bool) -> Node:
	var s: Node = load("res://scenes/main.tscn").instantiate()
	s.instant = instant
	root.add_child(s)
	return s


## Plays hints only, one after another, until the deal is won, no hint comes or MAX_STEPS pass.
## Returns {won, illegal, unsure, steps}.
func _play_by_hints(scene: Node, n: int) -> Dictionary:
	scene.new_deal(n)
	var out := {"won": false, "illegal": 0, "unsure": 0, "steps": 0}
	while not scene.done and out["steps"] < MAX_STEPS:
		scene.hint()
		var m: Dictionary = scene.hint_move
		if m.is_empty():
			break
		if not R.can_move(scene.st, m):
			out["illegal"] += 1
			break
		if not scene.hint_sure:
			out["unsure"] += 1
		scene._try(m, -1)
		out["steps"] += 1
	out["won"] = R.won(scene.st)
	return out


func _replays_to_win(st: Dictionary, line: Array) -> bool:
	var cur := st
	for m in line:
		if not R.can_move(cur, m):
			return false
		cur = R.apply(cur, m)
	return R.won(cur)


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _spawn(true)
	await _settle(5)

	# The deals: the fixed set, then the first 40 listed winnable deals.
	var deals: Array = WON_DEALS.duplicate()
	for i in 40:
		var n: int = Winnable.DEALS[i]
		if not deals.has(n):
			deals.append(n)
	for n in WON_DEALS:
		expect(Winnable.has(n), "deal %d is on the winnable list" % n)

	# Hint-only play wins every deal, with legal and sure hints throughout.
	var illegal_on: Array = []
	var unsure_on: Array = []
	var lost_on: Array = []
	for n in deals:
		var r := _play_by_hints(scene, n)
		if not r["won"]:
			lost_on.append(n)
		if r["illegal"] > 0:
			illegal_on.append(n)
		if r["unsure"] > 0:
			unsure_on.append(n)
	expect(lost_on.is_empty(), "hints alone win every listed deal checked (%d deals, not won: %s)" % [deals.size(), str(lost_on)])
	expect(illegal_on.is_empty(), "every hint move is legal (illegal on deals %s)" % str(illegal_on))
	expect(unsure_on.is_empty(), "every hint is sure on a listed deal (guessed on deals %s)" % str(unsure_on))

	# The first hint on deal 9: sure, explained as part of a way to win, and the kept line wins.
	scene.new_deal(9)
	scene.hint()
	expect(scene.hint_sure and scene.why_text().contains("This move is part of a way to win."), "the first hint on deal 9 is sure and explained")
	expect(not scene.hint_line.is_empty(), "a sure hint keeps the winning line")
	expect(_replays_to_win(scene.st, scene.hint_line), "the kept hint line replays to a win from the table as it is")

	# A stuck table lights no card and says there are no moves.
	var sn := R.stuck_deal(1)
	expect(sn != -1, "a stuck deal exists for the check")
	scene.new_deal(sn)
	scene.st = R.exhaust(R.deal(sn))
	scene.undo_stack.clear()
	scene.done = false
	scene.hint()
	expect(scene.stuck(), "the exhausted table has no move left")
	expect(scene.hint_move.is_empty(), "a stuck table lights no card")
	expect(scene.why_text() == "No moves left. Undo, or start a new deal.", "a stuck table shows the no-moves text")
	expect(scene.status.text.contains("No moves"), "the status line says there are no moves")

	# Undo, restart and a new deal clear the hint line; playing the hinted move moves it along.
	scene.new_deal(9)
	scene.hint()
	var before_len: int = scene.hint_line.size()
	scene._try(scene.hint_move, -1)
	expect(scene.hint_line.size() == before_len - 1 and scene.hint_line_key == R.key(scene.st), "playing the hinted move moves the line along")
	scene.undo()
	expect(scene.hint_line.is_empty(), "undo clears the hint line")
	scene.new_deal(9)
	scene.hint()
	scene._try(scene.hint_move, -1)
	scene.restart_deal()
	expect(scene.hint_line.is_empty(), "restart clears the hint line")
	scene.new_deal(9)
	scene.hint()
	expect(not scene.hint_line.is_empty(), "a hint on deal 9 caches a line")
	scene.new_deal(9)
	expect(scene.hint_line.is_empty(), "a new deal clears the hint line")

	# A spread search: the same first move as the instant search, for five listed deals.
	var frame_deals: Array = []
	for i in 5:
		frame_deals.append(Winnable.DEALS[i * 8])
	var first_instant := {}
	for n in frame_deals:
		scene.new_deal(n)
		scene.hint()
		first_instant[n] = scene.hint_move.duplicate()
	scene.queue_free()
	await _settle(2)
	_clean()

	var spread := _spawn(false)
	await _settle(5)
	var spanned := 0
	for n in frame_deals:
		spread.new_deal(n)
		spread.hint()
		var frames := 0
		while spread.advisor.busy and frames < 3000:
			await process_frame
			frames += 1
		if frames > 0:
			spanned += 1
		expect(not spread.advisor.busy, "deal %d: the spread search ends" % n)
		expect(spread.hint_sure and spread.hint_move == first_instant[n], "deal %d: the spread search gives the same first move" % n)
	expect(spanned >= 1, "at least one spread search went over frames (%d of 5)" % spanned)
	spread.queue_free()
	await _settle(2)
	_clean()

	print("test_hint_path: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
