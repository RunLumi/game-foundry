extends SceneTree
## Saved data (scripts/save.gd): the defaults and the file's name; thirty kinds of junk in every field fall back to
## the defaults; unknown keys and boards are dropped; what may not stand on a board is dropped (off the board,
## neither a screen nor a mark, a screen beside a screen); screens and marks pack and unpack to the same board; a
## backup restores the same boards and its display settings; backups of other games and versions are refused; a
## corrupt file or one of another version is a fresh start.

const Save = preload("res://scripts/save.gd")
const Board = preload("res://scripts/board.gd")
const Boards = preload("res://scripts/boards.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("save test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	Save.write(Save.defaults())
	Display.clear_saved()
	test_defaults()
	test_thirty_kinds_of_junk()
	test_unknown_keys_dropped()
	test_standing()
	test_pack()
	test_round_trip()
	test_backup_round_trip()
	test_restore_refuses_others()
	test_corrupt_file_is_fresh_start()
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Board 40 with two screens of its answer and a mark on a square that stays open, as the game writes it.
func _some() -> Dictionary:
	var board: Dictionary = Boards.all()[40]
	var own := {}
	for y in board["h"]:
		for x in board["w"]:
			var sq := Vector2i(x, y)
			if board["answer"].has(sq) and Board.screens(own) < 2:
				own[sq] = Board.SCREEN
			elif not board["answer"].has(sq) and own.size() == Board.screens(own) and Board.screens(own) == 2:
				own[sq] = Board.MARK
	return own


func _packed() -> Array:
	return Save.pack(Boards.all()[40], Board.clean(Boards.all()[40], _some()))


func _answer(i: int) -> Dictionary:
	var own := {}
	for sq in Boards.all()[i]["answer"]:
		own[sq] = Board.SCREEN
	return own


func _valid() -> Dictionary:
	var d := Save.defaults()
	var b7: Dictionary = Boards.all()[7]
	d["board"] = 40
	# Board 40 with two screens and a mark, board 7 with its whole answer, each as the game writes it.
	d["boards"] = {"40": _packed(), "7": Save.pack(b7, Board.clean(b7, _answer(7)))}
	d["done"] = {"7": 2, "8": 1}
	d["helped"] = {"40": true}
	d["finished"] = 5
	d["reduced_motion"] = true
	d["look"] = "dusk"
	d["lang"] = "de"
	return d


func test_defaults() -> void:
	var d := Save.defaults()
	expect(d["board"] == 0 and d["boards"].is_empty() and d["done"].is_empty() and d["helped"].is_empty() and d["finished"] == 0, "the defaults: the first board, nothing done")
	expect(d["look"] == "auto" and d["lang"] == "" and d["reduced_motion"] == false and not d.has("room"), "and the device's look and language")
	expect(Save.PATH == "user://still_house_v1.json" and Save.NAME == "Still House", "the game's own file and name")
	expect(Save.clean(null) == d and Save.clean([]) == d and Save.clean({}) == d, "a missing or empty save is the defaults")
	expect(_valid()["boards"]["40"].size() == 3 and _valid()["boards"]["40"].map(func(m: Array) -> int: return m[2]) .count(Board.MARK) == 1 and _valid()["boards"]["7"].size() == Boards.all()[7]["answer"].size(), "the good save holds screens and a mark")
	expect(Save.clean(_valid()) == _valid(), "a good save is kept as it is")
	expect(Save.clean(JSON.parse_string(JSON.stringify(_valid()))) == _valid(), "also after the way through a file")
	expect(Save.clean({"room": 40, "board": 3})["board"] == 3 and Save.clean({"room": 40})["board"] == 0, "the open board is read from its own key")


func test_thirty_kinds_of_junk() -> void:
	var junk: Array = [null, NAN, INF, -INF, 1e30, 99.5, 2.5, 1e12, -0.5, "", "x", "3", "true", [], [1], {}, {"a": 1},
		"middle ", "LARGE", [[]], -1e10, 8.25, "de-XX", [null], "dusk ", "-1", " ", "vi", 0.0001, "NaN"]
	expect(junk.size() == 30, "there are thirty kinds of junk (%d)" % junk.size())
	for v in junk:
		var raw := {}
		for field in Save.defaults():
			raw[field] = v
		expect(Save.clean(raw) == Save.defaults(), "junk in every field is the defaults: %s" % str(v))
		for field in ["boards", "done", "helped"]:
			raw = _valid()
			raw[field] = v
			var out := Save.clean(raw)
			expect(out[field].is_empty() and out["board"] == 40, "junk as %s costs only that: %s" % [field, str(v)])
			raw = _valid()
			raw[field]["40"] = v
			raw[field]["7"] = _valid()[field].get("7", true)
			out = Save.clean(raw)
			expect(out[field].size() <= 3 and out[field].has("7") and not out[field].has("40"), "junk for one board leaves the others: %s %s" % [field, str(v)])
			expect(out[field]["7"] == raw[field]["7"], "and leaves them as they were: %s %s" % [field, str(v)])


func test_unknown_keys_dropped() -> void:
	var raw := _valid()
	raw["evil"] = "x"
	raw["mirrors"] = [[1, 1, 1]]
	expect(Save.clean(raw) == _valid(), "unknown keys are dropped")
	for key in ["180", "-1", "x", "007", "1.5", ""]:
		expect(Save.clean({"done": {key: 2}})["done"].is_empty(), "there is no board %s" % key)
		expect(Save.clean({"boards": {key: _packed()}})["boards"].is_empty() and Save.clean({"helped": {key: true}})["helped"].is_empty(), "no screens and no help for board %s" % key)
	expect(Save.clean({"done": {"179": 2, "0": 1}})["done"] == {"179": 2, "0": 1}, "the first and the last board are there")
	expect(Save.clean({"board": 179})["board"] == 179 and Save.clean({"board": 180})["board"] == 0 and Save.clean({"board": -1})["board"] == 0, "the open board is one of the 180")
	expect(Save.clean({"done": {"3": 3, "4": 0, "5": 1}})["done"] == {"5": 1}, "done alone, or with the hint, nothing else")
	expect(Save.clean({"helped": {"3": true, "4": false, "5": 1, "6": "yes"}})["helped"] == {"3": true}, "helped, or not in the list")
	expect(Save.clean({"finished": 0, "done": {"1": 1, "2": 2}})["finished"] == 2, "at least as many finished as are done")


## What a save says stands on a board is taken only where the rules let it: screens and marks, on the board, no
## two screens side by side.
func test_standing() -> void:
	var board: Dictionary = Boards.all()[40]
	var w: int = board["w"]
	var kept := func(v: Variant) -> Dictionary: return Save.clean({"boards": {"40": v}})["boards"]
	var stands := func(v: Variant) -> Dictionary: return Save.unpack(board, kept.call(v).get("40"))
	expect(kept.call([[2, 3, 1]]) == {"40": [[2, 3, 1]]}, "a screen is kept")
	expect(kept.call([[2, 3, 2]]) == {"40": [[2, 3, 2]]}, "a mark is kept")
	expect(kept.call([[2.0, 3.0, 1.0]]) == {"40": [[2, 3, 1]]} and typeof(kept.call([[2.0, 3.0, 1.0]])["40"][0][0]) == TYPE_INT, "whole numbers from a file come back as whole numbers")
	expect(stands.call([[2, 3, 1], [4, 4, 2], [0, 0, 1]]) == {Vector2i(2, 3): Board.SCREEN, Vector2i(4, 4): Board.MARK, Vector2i(0, 0): Board.SCREEN}, "several things on a board are kept")
	expect(kept.call([[4, 4, 2], [2, 3, 1], [0, 0, 1]]) == {"40": [[0, 0, 1], [2, 3, 1], [4, 4, 2]]}, "and written row by row, whatever their order was")
	for bad in [[0, 0], [2, 3, 0], [2, 3, 3], [2, 3, 99], [2, 3, -1], [-1, 3, 1], [w, 3, 1], [2, board["h"], 1], [2, -1, 2], [2.5, 3, 1], [2, 3, 1.5], ["2", 3, 1], [2, 3, "1"],
			[2, 3, true], [2, 3, null], [NAN, 3, 1], [2, INF, 1], [2, 3, 1, 1], [], 5, null, "x", {}, [[]], [[2, 3, 1]]]:
		expect(kept.call([bad]).is_empty(), "nothing stands because of %s" % str(bad))
		expect(kept.call([bad, [0, 0, 1], [4, 4, 2]]) == {"40": [[0, 0, 1], [4, 4, 2]]}, "but what is good beside %s is kept" % str(bad))
	# Two screens side by side: the first in reading order stays, however the save lists them.
	for pair in [[[2, 3, 1], [3, 3, 1]], [[3, 3, 1], [2, 3, 1]]]:
		expect(stands.call(pair) == {Vector2i(2, 3): Board.SCREEN}, "of two saved screens side by side one stays (%s)" % str(pair))
	for pair in [[[2, 3, 1], [2, 4, 1]], [[2, 4, 1], [2, 3, 1]]]:
		expect(stands.call(pair) == {Vector2i(2, 3): Board.SCREEN}, "also one above the other (%s)" % str(pair))
	expect(stands.call([[2, 3, 1], [3, 4, 1]]).size() == 2, "corner to corner both stay")
	expect(stands.call([[2, 3, 1], [3, 3, 2], [2, 4, 2]]).size() == 3, "marks beside a screen stay")
	expect(stands.call([[2, 3, 1], [2, 3, 2]]) == {Vector2i(2, 3): Board.MARK} and stands.call([[2, 3, 2], [2, 3, 1]]) == {Vector2i(2, 3): Board.SCREEN}, "a square named twice holds one thing, the last")
	# A screen asked for on every square: what comes back keeps the rule.
	var all: Array = []
	for y in board["h"]:
		for x in w:
			all.append([x, y, 1])
	var own: Dictionary = stands.call(all)
	expect(own.size() == (w * int(board["h"]) + 1) / 2, "a save full of screens: every other square keeps one (%d)" % own.size())
	for sq in own:
		expect(own[sq] == Board.SCREEN and Board.inside(board, sq) and Board.refusal(own, sq) == "", "%s stands on the board with no screen beside it" % str(sq))
	all.reverse()
	expect(stands.call(all) == own, "the same whichever way the save lists them")
	expect(stands.call(all.map(func(m: Array) -> Array: return [m[0], m[1], 2])).size() == w * int(board["h"]), "a save full of marks is kept whole")
	var whole: Dictionary = Save.clean({"boards": {"40": Save.pack(board, _answer(40))}})
	expect(Board.is_done(board, Board.clean(board, Save.unpack(board, whole["boards"]["40"]))), "a whole answer comes back whole")
	expect(whole["done"].is_empty(), "screens alone do not make a board done")
	expect(Save.clean({"boards": {"40": []}})["boards"].is_empty() and Save.clean({"boards": {"40": Save.pack(board, {})}})["boards"].is_empty(), "an empty board is not kept")
	# The same squares on a smaller board: what lies past its edge is dropped.
	var small: Dictionary = Boards.all()[0]
	expect(Save.unpack(small, [[int(small["w"]), 0, 1], [0, int(small["h"]), 2], [int(small["w"]) - 1, int(small["h"]) - 1, 1]]) == {Vector2i(small["w"] - 1, small["h"] - 1): Board.SCREEN}, "unpack keeps to the board it is given")
	for junk in [null, 5, "x", {}, [1, 2, 3], [[1, 2]], 2.5]:
		expect(Save.unpack(small, junk).is_empty(), "unpack makes nothing of %s" % str(junk))


func test_pack() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var marks := 0
	var screens := 0
	for i in range(0, Boards.count(), 6):
		var board: Dictionary = Boards.all()[i]
		var own := {}
		expect(Save.pack(board, own).is_empty() and Save.unpack(board, []).is_empty() and Save.unpack(board, null).is_empty(), "board %d: an empty board packs to nothing" % i)
		for _k in 40:
			own = Board.with(board, own, Vector2i(rng.randi_range(0, board["w"] - 1), rng.randi_range(0, board["h"] - 1)), [Board.SCREEN, Board.SCREEN, Board.MARK, 0][rng.randi_range(0, 3)])
		screens += Board.screens(own)
		marks += own.size() - Board.screens(own)
		var packed := Save.pack(board, own)
		expect(packed.size() == own.size() and packed.all(func(m: Array) -> bool: return m.size() == 3 and own.get(Vector2i(m[0], m[1])) == m[2]), "board %d: every screen and mark is packed as [x, y, what]" % i)
		expect(Save.unpack(board, packed) == own and Board.clean(board, Save.unpack(board, packed)) == own, "board %d: packed and unpacked, the same stands there" % i)
		expect(Board.clean(board, Save.unpack(board, JSON.parse_string(JSON.stringify(packed)))) == own, "board %d: also after the way through a file" % i)
		var cleaned: Dictionary = Save.clean({"boards": {str(i): packed}})
		expect(Board.clean(board, Save.unpack(board, cleaned["boards"].get(str(i)))) == own, "board %d: and through clean()" % i)
		expect(Save.clean(cleaned) == cleaned, "board %d: cleaning twice changes nothing more" % i)
	expect(screens > 100 and marks > 50, "screens and marks were packed (%d, %d)" % [screens, marks])


func test_round_trip() -> void:
	var d := Save.clean(_valid())
	expect(Save.write(d), "the save is written")
	expect(Save.read() == d, "what is written reads back the same")


func test_backup_round_trip() -> void:
	var d := _valid()
	var clean_copy := Save.clean(d)
	var text := Save.backup(d)
	expect(text.contains("Still House"), "a backup names its game in plain text")
	var back := Save.restore(text)
	expect(back == clean_copy, "a backup restores the same game")
	expect(back["finished"] == 5 and back["boards"].size() == 2 and back["done"]["8"] == 1 and back["board"] == 40, "what is done and every screen come back")
	Feedback.set_sound(false)
	Display.set_large_text(true)
	var with_display := Save.backup(d)
	Feedback.set_sound(true)
	Display.set_large_text(false)
	Save.apply_display(with_display)
	expect(Feedback.sound_on == false and Display.large_text == true, "the display settings in a backup are applied")
	Feedback.set_sound(true)
	Display.set_large_text(false)
	Save.apply_display("{not json")
	expect(Feedback.sound_on and not Display.large_text, "a backup without readable display settings changes nothing")


func test_restore_refuses_others() -> void:
	var state := Save.clean(_valid())
	expect(not Save.restore(JSON.stringify({"game": "Still House", "version": 1, "state": state})).is_empty(), "a backup of this game is taken")
	for other_game in ["Mind the Piano", "Wake the Cat", "Half Turn", "still house", "Still House ", ""]:
		var other := JSON.stringify({"game": other_game, "version": 1, "state": state})
		expect(Save.restore(other).is_empty(), "a backup of another game is refused: %s" % other_game)
	var newer := JSON.stringify({"game": "Still House", "version": 2, "state": state})
	expect(Save.restore(newer).is_empty(), "a backup of another version is refused")
	var no_state := JSON.stringify({"game": "Still House", "version": 1, "state": [1, 2]})
	expect(Save.restore(no_state).is_empty(), "a backup whose state is not a dictionary is refused")
	var no_game := JSON.stringify({"version": 1, "state": state})
	expect(Save.restore(no_game).is_empty(), "a backup without a game name is refused")
	expect(Save.restore("not json at all").is_empty(), "text that is not JSON is refused")
	expect(Save.restore("[1, 2, 3]").is_empty(), "a JSON list is refused")
	var huge := "{\"game\": \"Still House\", \"version\": 1, \"pad\": \"" + "x".repeat(Save.MAX_BYTES) + "\"}"
	expect(Save.restore(huge).is_empty(), "a backup over the size limit is refused")


func test_corrupt_file_is_fresh_start() -> void:
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"state\": {\"finished\": 4")  # cut off half way
	f.close()
	expect(Save.read() == Save.defaults(), "a corrupt file on disk loads as a fresh start")
	expect(FileAccess.get_file_as_string(Save.PATH + ".damaged").contains("\"finished\": 4"), "and is kept beside the new one")
	f = FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 9, "state": Save.clean(_valid())}))
	f.close()
	expect(Save.read() == Save.defaults(), "a file of another version loads as a fresh start")
	Save.write(_valid())
	expect(Save.read() == Save.clean(_valid()), "a good save written to disk reads back")
	expect(not FileAccess.file_exists(Save.PATH + ".tmp"), "a write leaves no .tmp file behind")
