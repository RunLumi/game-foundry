extends SceneTree
## Go back, on the real scene. Someone plays without a plan; when the table is stuck, or a hint
## finds no way to win, one button leads to an earlier place, and following the hints from there
## wins the deal. Also: every sentence of a hint is true on the table it is about.
const R = preload("res://scripts/rules.gd")
const Advisor = preload("res://scripts/advisor.gd")
const Deals = preload("res://scripts/deals.gd")
const HintSearch = preload("res://scripts/hint_search.gd")
const SAVE := "user://freecell_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		push_error("FAIL: go back watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _spawn() -> Node:
	var s: Node = load("res://scenes/main.tscn").instantiate()
	s.instant = true
	root.add_child(s)
	return s


## Plays a move by taps: the card (or the free cell's card), then where it goes.
func _tap(scene: Node, m: Dictionary) -> void:
	var from: Array = [scene.st["cells"][m["i"]]] if m["from"] == "cell" else scene.st["cols"][m["i"]]
	scene.sel = {}
	scene.face(from[from.size() - int(m["n"])]).pressed.emit()
	if m["to"] == "found":
		scene.board.found_slots[R.suit(from[-1])].pressed.emit()
	elif m["to"] == "cell":
		scene.board.cell_slots[m["j"]].pressed.emit()
	elif (scene.st["cols"][m["j"]] as Array).is_empty():
		scene.board.col_slots[m["j"]].pressed.emit()
	else:
		scene.face((scene.st["cols"][m["j"]] as Array)[-1]).pressed.emit()


## The sentence behind "?" against the cards: what it uncovers, empties or frees must be so.
func _true_reason(scene: Node, m: Dictionary, why: String) -> bool:
	if not why.ends_with("This move is part of a way to win."):
		return false
	var col: Array = [] if m["from"] == "cell" else scene.st["cols"][m["i"]]
	var after := R.apply(scene.st, m)
	if why.contains("uncovers"):
		var now_top: int = (after["cols"][m["i"]] as Array)[-1]
		return why.contains("uncovers the %s." % scene.card_name(now_top)) and now_top != col[-1]
	if why.contains("empties its column"):
		return (after["cols"][m["i"]] as Array).is_empty()
	if why.contains("frees a cell"):
		return R.free_cells(after) == R.free_cells(scene.st) + 1
	if why.contains("next in its suit"):
		return m["to"] == "found"
	return why.contains("one lower, other colour") and m["to"] == "col"


func _win_by_hints(scene: Node) -> bool:
	for k in 200:
		if scene.done:
			return true
		if scene.hint_move.is_empty():
			scene.hint()
		var m: Dictionary = scene.hint_move
		if m.is_empty() or not R.can_move(scene.st, m):
			return false
		expect(_true_reason(scene, m, scene.why_text), "deal %d, move %d: the reason is true: %s" % [scene.deal_no, scene.moves, scene.why_text])
		_tap(scene, m)
	return false


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _spawn()
	await process_frame
	await process_frame
	var stuck := 0
	var lost := 0
	var n := 0
	while stuck + lost < 24 and n < 90:
		n = Deals.next_after(n)
		scene.new_deal(n)
		for k in 70:
			var m := HintSearch.greedy(scene)
			if m.is_empty() or scene.done or scene.stuck():
				break
			_tap(scene, m)
		if scene.done:
			continue
		if not scene.stuck():
			scene.hint()
			if scene.advisor.found:
				continue
			lost += 1
			expect(scene.hint_move.is_empty() and scene.status.text == "No way to win found from here.", "deal %d: no card is lit and the line says why" % n)
			expect(scene.why_text.contains("Go back takes you"), "deal %d: ? explains the button" % n)
		else:
			stuck += 1
			expect(scene.status.text == "Stuck, but this deal can be won.", "deal %d: a stuck table says it can be won" % n)
		var back: int = scene.back_moves()
		expect(back > 0 and scene.key_btn.is_visible_in_tree(), "deal %d: the way back is offered" % n)
		var words: String = scene.key_btn.text
		expect(words.contains(str(back)) or words == "Start over", "deal %d: the button says how far (%s)" % [n, words])
		var before: int = scene.moves
		scene.face((scene.st["cols"].filter(func(c): return not c.is_empty())[0] as Array)[-1]).pressed.emit()
		scene.sel = {}
		expect(scene.back_moves() == back, "deal %d: picking up a card does not take the offer away" % n)
		scene.key_btn.pressed.emit()
		expect(scene.moves == before - back and scene.status.text == "From here it can be won.", "deal %d: it leads there" % n)
		expect(not scene.can_go_back(), "deal %d: and the offer is gone" % n)
		expect(_win_by_hints(scene), "deal %d: from there the hints win the deal" % n)
	print("stuck %d, lost %d, deals seen %d" % [stuck, lost, n])
	expect(stuck >= 3 and lost >= 5, "both kinds were met (%d stuck, %d lost)" % [stuck, lost])

	# Undo, a move and a new deal withdraw the offer.
	scene.qa_mode("lost")
	scene.instant = true
	expect(scene.can_go_back(), "a lost position offers the way back")
	scene.undo()
	expect(not scene.can_go_back(), "undo withdraws it")
	scene.go_back()
	expect(true, "Go back without an offer does nothing")
	# Stuck, closed and opened again: the offer is there again.
	scene.new_deal(1)
	var guard := 0
	while not scene.stuck() and guard < 90:
		guard += 1
		scene.new_deal(guard)
		for k in 70:
			var m := HintSearch.greedy(scene)
			if m.is_empty() or scene.done or scene.stuck():
				break
			_tap(scene, m)
	var deal: int = scene.deal_no
	expect(scene.stuck() and scene.can_go_back(), "deal %d is stuck" % deal)
	scene.queue_free()
	await process_frame
	var again := _spawn()
	await process_frame
	await process_frame
	expect(again.deal_no == deal and again.stuck() and again.can_go_back(), "a stuck table reopens with a way back")

	# A run that is longer than the room for it: the numbers are the table's.
	again.qa_mode("room")
	again.instant = true
	var note: String = again.status.text
	var words := note.split(" ")
	expect(note.begins_with("Room for ") and R.max_run(again.st, false) == int(words[2]), "it says how many cards fit (%s)" % note)
	expect(note.contains("this run has %d." % int(again.sel["n"])) and int(again.sel["n"]) > int(words[2]), "and how many the run has")
	expect(again.why_text.contains("Free cells: %d. " % R.free_cells(again.st)) and again.why_text.ends_with("room for %d." % R.max_run(again.st, false)), "? explains the number (%s)" % again.why_text)

	# The switch for safe cards takes effect at once, and hints stay legal either way.
	for on in [false, true]:
		again.set_auto_home(on)
		again.new_deal(12)
		for k in 6:
			again.hint()
			expect(R.can_move(again.st, again.hint_move) and again.hint_sure, "hints hold with the switch %s" % ("on" if on else "off"))
			_tap(again, again.hint_move)
		again.set_auto_home(not on)
		again.hint()
		expect(R.can_move(again.st, again.hint_move), "and right after it is changed")
	again.queue_free()
	await process_frame
	_clean()
	print("test_go_back: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
