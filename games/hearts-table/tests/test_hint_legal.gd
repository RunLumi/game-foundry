extends SceneTree
## Hints and computer reasons over 300 seeded hands in the real scene. Pass hints are
## three distinct cards from the hand. Play hints are legal. Every reason has at most 16
## words and no exclamation mark. Computer seats get the same checks, and each computer
## turn is played by its own choice, which must be legal for that seat.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const HandLog = preload("res://scripts/hand_log.gd")
const HANDS := 300
const MAX_WORDS := 16
var checks := 0
var failures := 0
var positions := 0
var pass_positions := 0
var play_positions := 0
var computer_positions := 0
var longest := ""
var longest_words := 0
var longest_shown := ""
var longest_shown_words := 0
var families: Dictionary = {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(240.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: hint watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://hearts_v1.json", "user://hearts_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Groups a reason by its first three words with card names reduced to "<card>".
func _family(words: PackedStringArray) -> String:
	var out: Array = []
	for w in words.slice(0, 3):
		out.append("<card>" if w in R.RANK_WORDS or w in R.SUIT_WORDS else w)
	return " ".join(out)


func _check_reason(reason: String, where: String) -> void:
	var words: PackedStringArray = reason.split(" ", false)
	positions += 1
	expect(words.size() <= MAX_WORDS, "%s: reason has %d words, the limit is %d: %s" % [where, words.size(), MAX_WORDS, reason])
	expect(not "!" in reason, "%s: reason has an exclamation mark: %s" % [where, reason])
	expect(not reason.strip_edges().is_empty(), "%s: reason is not empty" % where)
	if words.size() > longest_words:
		longest_words = words.size()
		longest = reason
	var fam := _family(words)
	families[fam] = int(families.get(fam, 0)) + 1


func _check_pass_cards(cards: Array, hand: Array, where: String) -> void:
	var seen := {}
	for c in cards:
		seen[c] = true
	expect(cards.size() == R.PASS_COUNT, "%s: three cards are passed (%d)" % [where, cards.size()])
	expect(seen.size() == cards.size(), "%s: the passed cards are distinct" % where)
	for c in cards:
		expect(c in hand, "%s: a passed card is in the hand (%d)" % [where, c])


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = false  # computer turns are played below, one check at a time
	root.add_child(scene)
	for i in 4:
		await process_frame
	for h in HANDS:
		_deal(scene, h)
		_play_hand(scene)
	scene.queue_free()
	await process_frame
	_clean()
	print("hint positions=%d pass=%d play=%d computer=%d hands=%d" % [
		positions, pass_positions, play_positions, computer_positions, HANDS])
	print("longest reason: %d words: %s" % [longest_words, longest])
	print("longest play Why text with its card prefix: %d words: %s" % [longest_shown_words, longest_shown])
	print("reason families (first three words, card names as <card>):")
	var keys: Array = families.keys()
	keys.sort()
	for k in keys:
		print("  %4d  %s" % [families[k], k])
	print("hint checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _deal(scene: Node, h: int) -> void:
	scene.step_timer.stop()
	scene.scores = [0, 0, 0, 0]
	scene.hand_no = 1 + h % 4  # all four passing directions, including hold
	scene.next_seed = 5000 + h
	scene.deal()
	scene.step_timer.stop()


func _play_hand(scene: Node) -> void:
	var guard := 0
	while scene.phase != "hand_end" and scene.phase != "finished" and guard < 200:
		guard += 1
		scene.step_timer.stop()
		if scene.phase == "pass":
			_pass_decision(scene)
		elif scene.phase == "play" and scene.turn == 0:
			_human_decision(scene)
		elif scene.phase == "play":
			_computer_turn(scene, scene.turn)
		elif scene.phase == "trick":
			scene.collect()
		else:
			break
	expect(guard < 200, "a hand finishes within 200 steps")


func _pass_decision(scene: Node) -> void:
	scene.hint()
	pass_positions += 1
	var hand: Array = scene.hands[0].duplicate()
	var picks: Array = scene.pass_pick.duplicate()
	_check_pass_cards(picks, hand, "pass hint")
	var p: Array = AI.choose_pass(hand)
	expect(_same_cards(p, picks), "the pass hint is the computer's pass choice")
	var names := ", ".join(picks.map(func(c: int) -> String: return R.name_card(c)))
	expect(scene.why_text.begins_with("Pass: " + names), "the pass hint names the three cards: %s" % scene.why_text)
	var sentences := ["The queen of spades costs 13 points.", "These cards are the most likely to cost you points."]
	var tail: String = scene.why_text.substr(("Pass: " + names + ".").length()).strip_edges()
	expect(tail in sentences, "the pass hint ends with one short reason (%s)" % tail)
	_check_reason(tail, "pass hint")
	for s in [1, 2, 3]:
		var q: Array = AI.choose_pass(scene.hands[s])
		_check_pass_cards(q, scene.hands[s], "computer seat %d pass" % s)
		computer_positions += 1
	scene.confirm_pass()


func _human_decision(scene: Node) -> void:
	var legal: Array = R.legal(scene.hands[0], scene.trick, scene.broken, scene.first_trick())
	scene.hint()
	play_positions += 1
	var card: int = scene.hint_card
	expect(card in legal, "the play hint is a legal card (%s)" % R.name_card(card))
	var p: Dictionary = AI.choose(scene.context(0))
	expect(p["card"] == card, "the play hint is the computer's choice for you")
	var reason := HandLog.why_text(p["code"])
	_check_reason(reason, "play hint for you")
	var shown: String = scene.why_text
	expect(shown == "Play: %s. %s" % [R.name_card(card), reason], "the play hint shows its sentence and reason: %s" % shown)
	expect(shown.begins_with("Play: " + R.name_card(card) + "."), "the play hint names the hinted card")
	var shown_words: int = reason.split(" ", false).size()
	if shown_words > longest_shown_words:
		longest_shown_words = shown_words
		longest_shown = shown
	# Other seats' choices from this same position: reasons checked, cards from their hands.
	# Seats not on turn get a hypothetical choice from their own hand. A seat with no cards left has none.
	for s in [1, 2, 3]:
		if scene.hands[s].is_empty():
			continue
		var q: Dictionary = AI.choose(scene.context(s))
		expect(q["card"] in scene.hands[s], "computer seat %d chooses a card it holds" % s)
		_check_reason(HandLog.why_text(q["code"]), "computer seat %d" % s)
		computer_positions += 1
	scene.play_human(card)


func _computer_turn(scene: Node, seat: int) -> void:
	var ctx: Dictionary = scene.context(seat)
	var p: Dictionary = AI.choose(ctx)
	var legal: Array = R.legal(scene.hands[seat], scene.trick, scene.broken, scene.first_trick())
	expect(p["card"] in legal, "computer seat %d plays a legal card (%s)" % [seat, R.name_card(p["card"])])
	_check_reason(HandLog.why_text(p["code"]), "computer seat %d turn" % seat)
	computer_positions += 1
	scene._play(seat, p["card"], p["code"])


func _same_cards(a: Array, b: Array) -> bool:
	return JSON.stringify(a) == JSON.stringify(b)
