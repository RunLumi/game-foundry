extends SceneTree
## Go back, on the real scene. Someone plays listed winnable deals without a plan; when the table is
## stuck, or a hint proves that no way on clears the pyramid, the way back is offered. Its button says
## how far, pressing it goes exactly there, the offer is withdrawn by undo, a move or a new deal, a stuck
## table reopened from its save offers it again, and the hints from there win the deal. A deal proved
## impossible offers "Next deal", never Go back. Lost positions are checked against a larger search.
const R = preload("res://scripts/rules.gd")
const Advisor = preload("res://scripts/advisor.gd")
const Solver = preload("res://scripts/solver.gd")
const Winnable = preload("res://scripts/winnable_deals.gd")
const SAVE := "user://pyramid_v1.json"
const MAX_BLIND := 120  # moves played without a plan
const HINT_AT := [12, 24, 40, 60, 90, 120]  # moves after which a hint asks whether a way on remains
const TARGET := 24  # deals with a way back offered, at least
const STUCK_TARGET := 12
const LOST_TARGET := 12
const MAX_SEARCH := 120  # listed deals tried, in order, to find each kind
const WATCHDOG_S := 55.0
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(WATCHDOG_S).timeout.connect(func() -> void:
		push_error("FAIL: go back watchdog")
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


func _spawn() -> Node:
	var s: Node = load("res://scenes/main.tscn").instantiate()
	s.instant = true
	root.add_child(s)
	return s


## Plays deal n without a plan: always the first legal move (removals first, then the stock), for at
## most MAX_BLIND moves. When ask, a hint is asked at the moves in HINT_AT. Returns "stuck" when no
## move is left, "lost" when a hint proves that no way on clears the pyramid while moves remain, and
## "" otherwise.
func _play_blind(scene: Node, n: int, ask: bool) -> String:
	scene.new_deal(n)
	var steps := 0
	while steps < MAX_BLIND and not scene.done and not scene.stuck():
		var legal := R.legal_moves(scene.st)
		if legal.is_empty():
			break
		scene._try(legal[0], -1)
		steps += 1
		if ask and steps in HINT_AT and not scene.done and not scene.stuck():
			scene.hint()
			if scene.advisor.lost and not scene.stuck():
				return "lost"
	if scene.stuck() and scene.moves > 0:
		return "stuck"
	return ""


## Hints only, from the table as it is, until the deal is won. False if a hint is missing, illegal or
## not sure.
func _win_by_hints(scene: Node) -> bool:
	for k in 300:
		if scene.done:
			return true
		scene.hint()
		var m: Dictionary = scene.hint_move
		if m.is_empty() or not R.can_move(scene.st, m) or not scene.hint_sure:
			return false
		scene._try(m, -1)
	return scene.done


## The words the key button must show for the way back that is on offer.
func _back_words(scene: Node) -> String:
	var n: int = scene.back_moves()
	if scene.back_to() == Advisor.START:
		return "Start this deal again"
	return "Go back 1 move" if n == 1 else "Go back %d moves" % n


## Checks the way back of one deal: the offer, the button's words, pressing it, and the hints from there.
func _check_back(scene: Node, n: int, kind: String) -> void:
	var back: int = scene.back_moves()
	expect(scene.can_go_back() and back > 0, "deal %d (%s): the way back is offered" % [n, kind])
	if not scene.can_go_back():
		return
	if kind == "stuck":
		expect(scene.status.text == "Stuck, but this deal can be won.", "deal %d: a stuck table says it can be won (got '%s')" % [n, scene.status.text])
	else:
		expect(scene.hint_move.is_empty(), "deal %d: no card is lit when the hint says no way" % n)
		expect(scene.status.text == "This pyramid can't be cleared from here.", "deal %d: the status says this pyramid can't be cleared from here (got '%s')" % [n, scene.status.text])
		expect(scene.why_text().contains("Go back takes you"), "deal %d: why_text() explains Go back" % n)
	expect(scene.key_btn.visible and scene.key_btn.text == _back_words(scene), "deal %d: the button says how far (got '%s')" % [n, scene.key_btn.text])
	if kind == "stuck":
		scene.hint()
		expect(scene.why_text().contains("Go back"), "deal %d: why_text() explains the way back of a stuck table (got '%s')" % [n, scene.why_text()])
	var before: int = scene.moves
	var was_start: bool = scene.back_to() == Advisor.START
	scene.key_btn.pressed.emit()
	expect(scene.moves == before - back, "deal %d: Go back moves the deal back by %d (%d -> %d)" % [n, back, before, scene.moves])
	if was_start:
		expect(scene.moves == 0, "deal %d: Start this deal again goes to move 0" % n)
	expect(scene.status.text == "From here it can be won.", "deal %d: the status says it can be won from there" % n)
	expect(not scene.can_go_back(), "deal %d: the offer is gone after Go back" % n)
	expect(_win_by_hints(scene), "deal %d: from there the hints win the deal" % n)


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _spawn()
	await _settle(4)

	var stuck_n := 0
	var lost_n := 0
	var lost_positions: Array = []
	var seen := 0
	# First the deals that get stuck (no hints asked), then the deals a hint proves lost while moves remain.
	for ask in [false, true]:
		for n in Winnable.DEALS.slice(0, MAX_SEARCH):
			if (not ask and stuck_n >= STUCK_TARGET) or (ask and lost_n >= LOST_TARGET):
				break
			seen += 1
			var kind := _play_blind(scene, n, ask)
			if kind == "":
				continue
			if (kind == "stuck" and stuck_n >= STUCK_TARGET) or (kind == "lost" and lost_n >= LOST_TARGET):
				continue
			# A lost position is recorded before Go back moves the table away from it.
			if kind == "lost":
				lost_positions.append(R.copy(scene.st))
			_check_back(scene, n, kind)
			if kind == "stuck":
				stuck_n += 1
			else:
				lost_n += 1
	print("test_go_back: deals seen %d, stuck %d, lost %d" % [seen, stuck_n, lost_n])
	expect(stuck_n + lost_n >= TARGET, "at least %d deals offered the way back (%d)" % [TARGET, stuck_n + lost_n])
	expect(stuck_n >= 3 and lost_n >= 3, "both kinds were met (%d stuck, %d lost)" % [stuck_n, lost_n])

	# Truth: a lost position has no winning line, by a fresh search with a larger budget.
	var truth_checked := 0
	var wrong := 0
	for st in lost_positions.slice(0, 10):
		var s := Solver.new()
		s.begin(st)
		if s.search(200000) == Solver.WON:
			wrong += 1
		truth_checked += 1
	expect(truth_checked >= 10, "ten lost positions were checked (%d)" % truth_checked)
	expect(wrong == 0, "no position the advisor proved lost is won by a fresh search (%d wrong)" % wrong)

	# Withdrawn by undo, a move and a new deal: on the first lost deal found.
	var lost_deal := -1
	for n in Winnable.DEALS.slice(0, MAX_SEARCH):
		if _play_blind(scene, n, true) == "lost":
			lost_deal = n
			break
	expect(lost_deal != -1, "a lost deal exists for the withdraw checks")
	if lost_deal != -1:
		expect(scene.can_go_back(), "the lost deal offers the way back")
		scene.undo()
		expect(scene.stuck() or not scene.can_go_back(), "undo withdraws the offer")
		_play_blind(scene, lost_deal, true)
		var legal := R.legal_moves(scene.st)
		scene._try(legal[0], -1)
		expect(scene.stuck() or not scene.can_go_back(), "a move withdraws the offer")
		_play_blind(scene, lost_deal, true)
		scene.new_deal(Winnable.next_after(lost_deal))
		expect(not scene.can_go_back(), "a new deal withdraws the offer")

	# A stuck table saved and reopened offers the way back again.
	var stuck_deal := -1
	for n in Winnable.DEALS.slice(0, MAX_SEARCH):
		if _play_blind(scene, n, false) == "stuck":
			stuck_deal = n
			break
	expect(stuck_deal != -1, "a stuck deal exists for the reopen check")
	if stuck_deal != -1:
		scene.persist()
		scene.queue_free()
		await _settle(2)
		scene = _spawn()
		await _settle(4)
		expect(scene.deal_no == stuck_deal and scene.stuck(), "the stuck table comes back from the save")
		expect(scene.can_go_back(), "a reopened stuck table offers the way back again")
		# The save keeps only the last 40 undo places, so the way back may now lead to the start.
		expect(scene.key_btn.visible and (scene.key_btn.text.begins_with("Go back") or scene.key_btn.text == "Start this deal again"), "the reopened button offers the way back (got '%s')" % scene.key_btn.text)

	# A deal proved impossible: the hint says so and offers Next deal, never Go back.
	scene.winnable_only = false
	var impossible: Array = []
	for n in range(1, 61):
		var s := Solver.new()
		s.begin(R.deal(n))
		if s.search(12000) == Solver.LOST:
			impossible.append(n)
			if impossible.size() >= 2:
				break
	expect(impossible.size() >= 1, "a proved impossible deal exists among deals 1-60 (%s)" % str(impossible))
	for n in impossible:
		expect(not Winnable.has(n), "deal %d is not on the winnable list" % n)
		scene.new_deal(n)
		scene.hint()
		expect(scene.advisor.lost and not scene.can_go_back(), "deal %d: a hint proves it lost with nothing earlier to return to" % n)
		expect(scene.status.text == "This deal can't be cleared.", "deal %d: the status says this deal can't be cleared (got '%s')" % [n, scene.status.text])
		expect(scene.key_btn.visible and scene.key_btn.text == "Next deal", "deal %d: the button offers Next deal (got '%s')" % [n, scene.key_btn.text])
	# A lost table of a deal nobody has proved impossible: the text speaks of this table only.
	var unproven := 0
	for pair in [[7, 13], [1, 3]]:
		scene.new_deal(pair[0])
		for k in pair[1]:
			scene._try(R.best_move(scene.st), -1)
		scene.hint()
		if scene.deal_lost():
			unproven += 1
			expect(not scene.deal_impossible() and scene.status.text == "This pyramid can't be cleared from here.", "deal %d: nothing is said about the whole deal (got '%s')" % [pair[0], scene.status.text])
	expect(unproven > 0, "a lost table without a proof for its deal was met (%d)" % unproven)
	# Asking again while the search runs puts a chosen card down on the screen as well.
	scene.new_deal(9)
	scene.hint()
	scene.hint_line = []
	scene.sel = R.exposed_locs(scene.st)[0]
	scene.render()
	var chosen: Control = scene.face(scene.selected_card())
	expect(chosen.lifted, "the chosen card is lifted")
	scene.advisor.busy = true
	scene.hint()
	expect(not chosen.lifted, "and lies flat after Hint")
	scene.advisor.busy = false
	scene.winnable_only = true

	scene.queue_free()
	await _settle(2)
	_clean()
	print("test_go_back: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
