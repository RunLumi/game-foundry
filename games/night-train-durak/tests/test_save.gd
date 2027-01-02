extends SceneTree
## Damaged, old and hostile save files: each one is written to disk and the real scene is
## started on it. It must never crash, and must come up with a sound hand: a fresh one when
## the saved hand cannot be trusted, the saved one with cleaned settings when only the settings
## are wrong. Prints checks=N failures=M.
const Save = preload("res://scripts/save.gd")
const Rules = preload("res://scripts/rules.gd")
const Display = preload("res://scripts/kit/display.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(180.0).timeout.connect(func() -> void:
		push_error("FAIL: watchdog")
		quit(1))
	call_deferred("_run")


func _done() -> void:
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)


func _scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	return scene

const OPTS := {"transfer": false, "neighbours_only": false, "first_five": true}


func _write(text: String) -> void:
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _wrap(game: Variant, extra: Dictionary = {}) -> String:
	var state := Save.fresh()
	state["game"] = game
	for key in extra:
		state[key] = extra[key]
	return JSON.stringify({"version": 1, "state": state})


## A dealt hand in which the player is to move, so loading it plays nothing.
func _good() -> Dictionary:
	for candidate in range(9, 60):
		var s: Dictionary = Rules.new_hand(2, candidate, OPTS)
		if int(s["turn"]) == 0:
			return s
	return {}


func _broken_games() -> Dictionary:
	var good := _good()
	var out := {}
	var g: Dictionary
	g = good.duplicate(true); g.erase("hands"); out["no hands"] = g
	g = good.duplicate(true); g["hands"][0][0] = g["hands"][1][0]; out["a card twice"] = g
	g = good.duplicate(true); g["hands"][0][0] = 99; out["a card out of range"] = g
	g = good.duplicate(true); g["hands"][0][0] = -4; out["a negative card"] = g
	g = good.duplicate(true); g["hands"][0][0] = 1.5; out["half a card"] = g
	g = good.duplicate(true); g["hands"] = "six cards"; out["hands as text"] = g
	g = good.duplicate(true); g["players"] = 7; out["seven players"] = g
	g = good.duplicate(true); g["trump"] = 9; out["a fifth suit"] = g
	g = good.duplicate(true); g["phase"] = "banana"; out["an unknown phase"] = g
	g = good.duplicate(true); g["turn"] = 12; out["a turn for nobody"] = g
	g = good.duplicate(true); g["table"] = [[1], "x", 3]; out["a table of odd things"] = g
	g = good.duplicate(true); g["talon"] = []; out["a deck that vanished"] = g
	g = good.duplicate(true); g["discard"] = range(36); out["every card beaten as well"] = g
	g = good.duplicate(true); g["seed"] = 1.0e300; out["a seed beyond counting"] = g
	g = good.duplicate(true); g["opts"] = []; out["options as a list"] = g
	g = good.duplicate(true); g["defender"] = g["lead"]; out["attacking oneself"] = g
	g = good.duplicate(true); g["v"] = 2; out["a hand from a later version"] = g
	g = good.duplicate(true); g["limit"] = -1; out["a negative limit"] = g
	g = good.duplicate(true); g["fool"] = 1; out["a fool before the end"] = g
	g = good.duplicate(true); g["last_bout"] = "yes"; out["a last bout that is a word"] = g
	g = good.duplicate(true); g["hands"].append([]); out["a third hand at a table for two"] = g
	g = good.duplicate(true); g["seen"] = [[0, 1, 2], []]; out["seen cards nobody holds"] = g
	return out


func _run() -> void:
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var good := _good()
	expect(Rules.valid(good), "the reference hand is valid")
	var deep := "[".repeat(600) + "]".repeat(600)
	# name -> text of the file. All of these must load as a fresh game.
	var fresh_cases := {
		"empty file": "", "one space": " ", "plain words": "the train left without me", "null": "null", "a number": "42",
		"a list": "[1,2,3]", "an empty object": "{}", "truncated": _wrap(good).left(200), "control characters": "\u0001\u0002\ufffd\u0007{{{",
		"version 2": JSON.stringify({"version": 2, "state": Save.fresh()}), "version as text": JSON.stringify({"version": "1", "state": {"game": good}}),
		"version 1.5": JSON.stringify({"version": 1.5, "state": {"game": good}}), "no state": JSON.stringify({"version": 1}),
		"state is a list": JSON.stringify({"version": 1, "state": [good]}), "state is null": "{\"version\":1,\"state\":null}",
		"no game": JSON.stringify({"version": 1, "state": {"players": 3}}), "empty game": _wrap({}), "game is a list": _wrap([1, 2]),
		"game is text": _wrap("durak"), "very deep": "{\"version\":1,\"state\":{\"game\":%s}}" % deep, "NaN inside": "{\"version\":1,\"state\":{\"game\":{\"v\":NaN}}}",
		"twice the file": _wrap(good) + _wrap(good),
	}
	var broken := _broken_games()
	for key in broken:
		fresh_cases[key] = _wrap(broken[key])
	for key in fresh_cases:
		_write(fresh_cases[key])
		var main := _scene()
		for i in 2: await process_frame
		var ok: bool = is_instance_valid(main) and Rules.valid(main.game) and int(main.data["hand_no"]) == 1 and int(main.data["stats"]["hands"]) == 0
		expect(ok, "%s: loads as a fresh, sound hand" % key)
		expect(Rules.valid(main.read_data().get("game")), "%s: the file is sound again afterwards" % key)
		main.queue_free()
		await process_frame
	# A sound hand with unsound settings around it: the hand is kept, the rest is cleaned.
	var rough := {
		"players": 99, "level": -3, "coach": 1.0e9, "lang": "xx_YY", "reduce_motion": "yes", "four_colour": 3, "punch": null,
		"opts": {"transfer": "on", "first_five": 0}, "stats": {"hands": -5, "stations": "many", "teas": 1.0e30, "fool": 2.5},
		"last_fool": 44, "hand_no": -1, "journey": "x", "hint": {"why": "drop table", "cards": [99, -1, "a"]},
		"nudge": {"asked": 1, "sent": ["a", 1.5, 3], "lines": {"open_hand:1": "x", "ok:2": 5}, "ignored": -9},
	}
	_write(_wrap(good, rough))
	var kept := _scene()
	for i in 2: await process_frame
	expect(JSON.stringify(kept.game) == JSON.stringify(good), "a sound hand is kept when its settings are not")
	var d: Dictionary = kept.data
	expect(d["players"] == 2 and d["level"] == 1 and d["lang"] == "" and d["reduce_motion"] == false and d["punch"] == true, "odd settings fall back to the defaults")
	expect(d["opts"] == OPTS, "odd rule switches fall back to the defaults")
	expect(d["stats"]["hands"] == 0 and d["stats"]["stations"] == 0 and d["stats"]["teas"] == 0 and d["stats"]["fool"] == 0, "odd statistics count as zero")
	expect(d["last_fool"] == -1 and (d["hint"] as Dictionary).is_empty(), "an odd fool and an odd hint are dropped")
	expect(d["nudge"]["sent"] == [3] and d["nudge"]["lines"] == {"ok:2": 5} and d["nudge"]["ignored"] == 0, "only whole numbers survive in the nudge record")
	kept.queue_free()
	await process_frame
	# A float-typed but sound hand (what JSON gives back) resumes as itself.
	_write(_wrap(good, {"players": 3.0, "level": 2.0}))
	var floats := _scene()
	for i in 2: await process_frame
	expect(JSON.stringify(floats.game) == JSON.stringify(good) and floats.data["players"] == 3 and floats.data["level"] == 2, "whole floats are read as whole numbers")
	expect(typeof(floats.game["trump"]) == TYPE_INT and typeof(floats.game["hands"][0][0]) == TYPE_INT, "the resumed hand holds ints, not floats")
	floats.queue_free()
	await process_frame
	Save.clear()
	print("cases=%d" % (fresh_cases.size() + 2))
	_done()
