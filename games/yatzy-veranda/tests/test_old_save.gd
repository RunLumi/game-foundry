extends SceneTree
## Saves written by 1.0.3 open in this version: the game in progress goes on, records stay, finished
## games are already leaves on the vine, and dice after the update come from a new seed.
const Save = preload("res://scripts/save.gd")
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


func _open(state: Dictionary) -> Node:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": state}))
	f.close()
	var g: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	for i in 3:
		await process_frame
	return g


func _run() -> void:
	var state := {"style": 0, "mode": 1, "names": ["You", "Maren"], "cards": [{"ones": 3.0, "yatzy": 50.0}, {"chance": 24.0, "sixes": 18.0}],
		"turn": 0, "round": 4, "dice": [2, 2, 5, 6, 1], "last_dice": [1, 1, 1, 4, 4], "held": 3, "rolls": 2, "undo": {},
		"best": [233, 198], "games": 14, "wins": 6, "losses": 5, "coach": 3, "reduced_motion": true}
	var g: Node = await _open(state)
	expect(g.dice == [2, 2, 5, 6, 1] and g.held == 3 and g.rolls == 2, "the turn goes on")
	expect(g.cards[0] == {"ones": 3, "yatzy": 50} and g.cards[1] == {"chance": 24, "sixes": 18}, "both cards are there")
	expect(g.best == [233, 198] and [g.games, g.wins, g.losses] == [14, 6, 5], "records stay")
	expect(g.results.size() == 14 and g.results.count(0) == 14, "fourteen finished games are fourteen leaves")
	expect(g.reduced_motion and g.coach == 3 and g.lang == "" and g.same_dice, "settings stay, new ones have their defaults")
	expect(not g.shared and g.seed_no > 0, "a running game keeps separate dice")
	expect(not g.traced and not Save.parse_game(g.snapshot(), RandomNumberGenerator.new())["traced"], "its earlier dice came from no seed, and that stays known")
	g.roll()
	expect(g.dice.slice(0, 2) == [2, 2] and g.rolls == 3, "kept dice stay in the next roll")
	g.start_game(1, 0)
	expect(g.shared and g.traced, "the next game against Maren has the same dice for both")
	g.queue_free()
	await process_frame
	state["mode"] = 2
	state["names"] = ["Ada", "Bo"]
	g = await _open(state)
	expect(g.name_of(0) == "Ada" and g.name_of(1) == "Bo", "typed names stay")
	g.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("test_old_save checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
