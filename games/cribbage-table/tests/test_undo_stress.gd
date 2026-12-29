extends SceneTree
## Random play in the real scene, at least 1,200 seeded actions: pick, discard, human_play (with
## double taps and illegal cards), hint, undo, count, deal, restart, persist and reload from the
## save file. After every action the 52 cards sit in exactly one place, scores stay 0..121, the back
## peg is never ahead, the pegging total is at most 31 and is the sum of the cards played. undo()
## restores the exact state from before the last card, and does nothing after the throw, during the
## count and after the end.
const R = preload("res://scripts/rules.gd")
const MAIN := "res://scenes/main.tscn"
const SAVE := "user://playtest_v1.json"
const MIN_ACTIONS := 1200
const MAX_ACTIONS := 5000
var checks := 0
var failures := 0
var rng := RandomNumberGenerator.new()
var live: Node = null
# Scenes taken out of the tree at a reload. Their win timers may still fire, so they are kept alive.
var graveyard: Array = []
# The undo stack as the game should hold it, oldest first: state_of() before each card you played.
var model: Array = []
var actions := 0
var undos := 0
var reloads := 0
var matches := 0
var counts := 0
var hints := 0

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(280.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: undo stress watchdog")
		quit(1))
	call_deferred("run")


func clear_save() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func fresh_scene(seed_value: int) -> Node:
	var scene = load(MAIN).instantiate()
	scene.next_seed = seed_value
	root.add_child(scene)
	await process_frame
	return scene


## What undo() restores, and what a play changes.
func state_of(s) -> Dictionary:
	return {"hands": s.hands.duplicate(true), "kept": s.kept.duplicate(true), "seq": s.seq.duplicate(),
		"total": s.total, "turn": s.turn, "last": s.last, "passed": s.passed.duplicate(),
		"scores": s.scores.duplicate(), "before": s.before.duplicate()}


func full_state(s) -> Dictionary:
	var d := state_of(s)
	d["crib"] = s.crib.duplicate()
	d["starter"] = s.starter
	d["stock"] = s.stock.duplicate()
	d["phase"] = s.phase
	d["dealer"] = s.dealer
	return d


## Every card the hand holds, in its one place: in hand, played, in the crib, in the stock or the starter.
func accounted(s) -> Array:
	var out: Array = []
	out.append_array(s.hands[0])
	out.append_array(s.hands[1])
	for p in 2:
		for c in s.kept[p]:
			if not c in s.hands[p]:
				out.append(c)
	out.append_array(s.crib)
	out.append_array(s.stock)
	if s.starter >= 0:
		out.append(s.starter)
	return out


func check_state(label: String) -> void:
	var s = live
	var cards := accounted(s)
	var seen := {}
	for c in cards:
		seen[c] = true
	# A finished match opened again after a restart has a score and no cards on the table.
	var cleared: bool = s.phase == "finished" and cards.is_empty()
	expect(cleared or (cards.size() == 52 and seen.size() == 52), "%s: 52 distinct cards, got %d listed %d distinct" % [label, cards.size(), seen.size()])
	var run := 0
	for c in s.seq:
		run += R.value(c)
	for p in 2:
		expect(s.scores[p] >= 0 and s.scores[p] <= 121, "%s: score %d in 0..121" % [label, s.scores[p]])
		expect(s.before[p] <= s.scores[p], "%s: back peg %d not ahead of %d" % [label, s.before[p], s.scores[p]])
	expect(s.total <= 31 and s.total == run, "%s: total %d is the cards played (%d)" % [label, s.total, run])
	if s.phase != "peg":
		model.clear()
	expect(s.can_undo() == (model.size() > 0), "%s: undo is there exactly when the stack holds a card" % label)


func set_reduced(on: bool) -> void:
	live.reduced_motion = on
	live.motion.reduced_motion = on
	live.instant = on


## Saves, takes the scene out of the tree and loads a new one from the file.
func reload() -> void:
	reloads += 1
	var pre := full_state(live)
	live.persist()
	root.remove_child(live)
	graveyard.append(live)
	live = await fresh_scene(rng.randi_range(0, 1000000))
	model.clear()
	var post := full_state(live)
	if pre["phase"] == "discard" or pre["phase"] == "peg":
		expect(post == pre, "reload: a hand in %s comes back identical" % pre["phase"])
	else:
		expect(post["scores"] == pre["scores"] and post["before"] == pre["before"], "reload: scores kept after %s" % pre["phase"])


func play(c: int) -> void:
	var s = live
	var pre := state_of(s)
	var legal: Array = R.legal(s.hands[0], s.total) if s.turn == 0 else []
	if c in legal:
		model.append(pre)
	s.human_play(c)
	var mid := state_of(s)
	s.human_play(c)  # a double tap: the card is gone, so nothing may happen
	expect(state_of(s) == mid, "double tap: the same card is played once")
	if c in legal:
		expect(state_of(s) != pre, "play: a legal card changes the hand")


## Two taps on a card: the first selects it, the second plays it.
func play_by_taps(c: int) -> void:
	var s = live
	var pre := state_of(s)
	var legal: Array = R.legal(s.hands[0], s.total) if s.turn == 0 else []
	if c in legal:
		model.append(pre)
	s.pick(c)
	s.pick(c)
	if c in legal:
		expect(state_of(s) != pre, "two taps: a legal card is played")


func undo_step() -> void:
	var s = live
	if not model.is_empty() and s.can_undo():
		var snap: Dictionary = model.pop_back()
		s.undo()
		undos += 1
		expect(state_of(s) == snap, "undo: exact state from before your last card")
		expect(s.phase == "peg", "undo: stays in the pegging")
	else:
		var pre := state_of(s)
		s.undo()
		expect(state_of(s) == pre, "undo: no effect with nothing to undo (%s)" % s.phase)


func hint_step() -> void:
	var s = live
	var pre := state_of(s)
	s.hint()
	expect(state_of(s) == pre, "hint: changes no hand, score or turn")
	if s.my_turn():
		hints += 1
		expect(s.why_text != "" and s.selected.size() >= 1, "hint: lifts cards with a reason")
		expect(s.phase != "peg" or s.selected[0] in R.legal(s.hands[0], s.total), "hint: the lifted card is legal")


## A tap on a card that is not yours to play: nothing changes.
func junk_pick() -> void:
	var s = live
	var pre := state_of(s)
	var c := rng.randi_range(0, 51)
	while c in s.hands[0]:
		c = (c + 1) % 52
	s.pick(c)
	s.human_play(c)
	expect(state_of(s) == pre, "junk tap: a card not in your hand changes nothing")


## The main button: counts one step, or deals (or restarts) when the count is over.
func act_step() -> void:
	var s = live
	s.next_seed = rng.randi_range(0, 1000000)
	if s.phase == "counted" and s.count_index < s.count_steps.size():
		s._reveal_next()
		counts += 1
		return
	var was: String = s.phase
	s.act()
	if was == "counted":
		counts += 1
		set_reduced(rng.randf() < 0.5)  # the next count runs at once or step by step


func step() -> void:
	actions += 1
	var s = live
	var r := rng.randf()
	match s.phase:
		"discard":
			if r < 0.45 and not s.hands[0].is_empty():
				s.pick(s.hands[0][rng.randi_range(0, s.hands[0].size() - 1)])
			elif r < 0.6:
				s.discard()
			elif r < 0.7:
				hint_step()
			elif r < 0.75:
				undo_step()
			elif r < 0.85:
				junk_pick()
			else:
				await reload()
		"peg":
			if s.turn != 0:
				expect(false, "pegging rests on your turn, got turn %d" % s.turn)
				return
			var legal: Array = R.legal(s.hands[0], s.total)
			if legal.is_empty():
				expect(false, "pegging rests on a turn with a legal card")
				return
			if r < 0.4:
				play(legal[rng.randi_range(0, legal.size() - 1)])
			elif r < 0.5:
				play_by_taps(legal[rng.randi_range(0, legal.size() - 1)])
			elif r < 0.56:
				var bad := rng.randi_range(0, 51)
				while bad in legal:
					bad = (bad + 1) % 52
				play(bad)
			elif r < 0.66:
				hint_step()
			elif r < 0.8:
				undo_step()
			elif r < 0.9:
				junk_pick()
			else:
				await reload()
		"counted":
			if r < 0.5:
				act_step()
			elif r < 0.6:
				undo_step()
			elif r < 0.7:
				hint_step()
			else:
				await reload()
		_:
			if r < 0.5:
				act_step()
			elif r < 0.7:
				s.next_seed = rng.randi_range(0, 1000000)
				s.deal()
				expect(s.phase == "finished", "deal after the end stays finished")
			elif r < 0.85:
				undo_step()
			else:
				await reload()


func run() -> void:
	clear_save()
	live = await fresh_scene(1)
	rng.seed = 4711
	set_reduced(true)
	var was_finished := false
	while actions < MIN_ACTIONS and actions < MAX_ACTIONS:
		await step()
		if live.phase == "finished" and not was_finished:
			matches += 1
		was_finished = live.phase == "finished"
		check_state("action %d (%s, scores %s)" % [actions, live.phase, str(live.scores)])
	expect(actions >= MIN_ACTIONS, "at least %d actions, got %d" % [MIN_ACTIONS, actions])
	expect(undos >= 20, "undo exercised at least 20 times, got %d" % undos)
	expect(reloads >= 50, "reload exercised at least 50 times, got %d" % reloads)
	expect(hints >= 20 and counts >= 20, "hints (%d) and counts (%d) exercised" % [hints, counts])
	expect(matches >= 1, "at least one match reached 121")
	print("test_undo_stress actions=%d undos=%d reloads=%d matches=%d" % [actions, undos, reloads, matches])
	await create_timer(2.5).timeout
	for g in graveyard:
		g.free()
	live.queue_free()
	await process_frame
	clear_save()
	print("test_undo_stress checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
