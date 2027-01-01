extends SceneTree
## Saved data (scripts/save.gd): the defaults; thirty kinds of junk in every field fall back to the defaults;
## unknown keys and boards are dropped; paper that may not lie there is dropped (a square without its twin, under
## another pin, off the board, of a pin that is not there); a backup restores the same boards and its display
## settings; other backups are refused; a corrupt file is a fresh start.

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
	test_paper()
	test_pack()
	test_round_trip()
	test_backup_round_trip()
	test_backup_of_every_board()
	test_restore_refuses_others()
	test_corrupt_file_is_fresh_start()
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## A bare square of board 40 with its pin in the answer, and the twin: [[x, y, pin], [x, y, pin]].
func _pair(skip: int = 0) -> Array:
	var board: Dictionary = Boards.all()[40]
	for sq in board["answer"]:
		if not board["home"].has(sq):
			if skip > 0:
				skip -= 1
				continue
			var pin: int = board["answer"][sq]
			var other := Board.twin(board, pin, sq)
			return [[sq.x, sq.y, pin], [other.x, other.y, pin]]
	return []


func _valid() -> Dictionary:
	var d := Save.defaults()
	var b7: Dictionary = Boards.all()[7]
	d["board"] = 40
	# Board 40 with one pair of squares, board 7 with its whole answer, each as the game writes it.
	d["boards"] = {"40": _pair(), "7": Save.pack(b7, Board.clean(b7, b7["answer"]))}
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
	expect(Save.PATH == "user://half_turn_v1.json" and Save.NAME == "Half Turn", "the game's own file and name")
	expect(Save.clean(null) == d and Save.clean([]) == d and Save.clean({}) == d, "a missing or empty save is the defaults")
	expect(_valid()["boards"]["40"].size() == 2 and _valid()["boards"]["7"].size() == 25 - Boards.all()[7]["home"].size(), "the good save holds paper")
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
		expect(Save.clean({"boards": {key: _pair()}})["boards"].is_empty() and Save.clean({"helped": {key: true}})["helped"].is_empty(), "no paper and no help for board %s" % key)
	expect(Save.clean({"done": {"179": 2, "0": 1}})["done"] == {"179": 2, "0": 1}, "the first and the last board are there")
	expect(Save.clean({"board": 179})["board"] == 179 and Save.clean({"board": 180})["board"] == 0 and Save.clean({"board": -1})["board"] == 0, "the open board is one of the 180")
	expect(Save.clean({"done": {"3": 3, "4": 0, "5": 1}})["done"] == {"5": 1}, "done alone, or with the hint, nothing else")
	expect(Save.clean({"helped": {"3": true, "4": false, "5": 1, "6": "yes"}})["helped"] == {"3": true}, "helped, or not in the list")
	expect(Save.clean({"finished": 0, "done": {"1": 1, "2": 2}})["finished"] == 2, "at least as many finished as are done")


## Paper from a save lies only where the rules let it: in pairs, on the board, not under another pin.
func test_paper() -> void:
	var board: Dictionary = Boards.all()[40]
	var pair := _pair()
	var kept := func(v: Variant) -> Dictionary: return Save.clean({"boards": {"40": v}})["boards"]
	expect(kept.call(pair) == {"40": pair}, "a square and its twin are kept")
	expect(kept.call([pair[1], pair[0]]).get("40", []).size() == 2, "in either order")
	expect(kept.call([pair[0]]).is_empty() and kept.call([pair[1]]).is_empty(), "a square without its twin is dropped")
	expect(kept.call([pair[0], [pair[1][0], pair[1][1], (pair[1][2] + 1) % board["pins"].size()]]).is_empty(), "also when the twin is said to be another pin's")
	for bad in [[0, 0], [pair[0][0], pair[0][1], 99], [pair[0][0], pair[0][1], -1], [-1, pair[0][1], pair[0][2]], [9, pair[0][1], pair[0][2]],
			[pair[0][0] + 0.5, pair[0][1], pair[0][2]], [str(pair[0][0]), pair[0][1], pair[0][2]], [pair[0][0], pair[0][1], pair[0][2], 1], 5, null, "x", {}, [[]]]:
		expect(kept.call([bad, pair[1]]).is_empty(), "no paper from %s, and none for the twin left alone" % str(bad))
		expect(kept.call([bad, pair[0], pair[1]]) == {"40": pair}, "but a good pair beside %s is kept" % str(bad))
	# Every pin asked for every square: what comes back is only what that pin may have.
	for pin in board["pins"].size():
		var all: Array = []
		for y in board["h"]:
			for x in board["w"]:
				all.append([x, y, pin])
		var own := Board.clean(board, Save.unpack(board, kept.call(all).get("40")))
		for sq in own:
			expect(own[sq] == board["home"].get(sq, pin) and Board.refusal(board, own[sq], sq) == "" and own.get(Board.twin(board, own[sq], sq), -1) == own[sq], "pin %d: %s lies where it may, with its twin" % [pin, str(sq)])
		for sq in board["home"]:
			expect(own[sq] == board["home"][sq], "pin %d: no paper over another pin's square %s" % [pin, str(sq)])
	for sq in board["home"]:
		var other: int = (board["home"][sq] + 1) % board["pins"].size()
		var t := Board.twin(board, other, sq)
		expect(kept.call([[sq.x, sq.y, other], [t.x, t.y, other]]).is_empty(), "no paper of pin %d on %s, which lies under pin %d" % [other, str(sq), board["home"][sq]])
		expect(kept.call([[sq.x, sq.y, board["home"][sq]]]).is_empty(), "the squares under the pins are not kept in the save: they are always there")
	var whole: Dictionary = Save.clean({"boards": {"40": Save.pack(board, board["answer"])}})
	expect(Board.is_done(board, Board.clean(board, Save.unpack(board, whole["boards"]["40"]))), "a whole answer comes back whole")
	expect(Save.clean({"boards": {"40": Save.pack(board, board["answer"])}, "done": {}})["done"].is_empty(), "paper alone does not make a board done")
	expect(Save.clean({"boards": {"40": []}})["boards"].is_empty() and Save.clean({"boards": {"40": Save.pack(board, Board.bare(board))}})["boards"].is_empty(), "a bare board is not kept")


func test_pack() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in range(0, Boards.count(), 6):
		var board: Dictionary = Boards.all()[i]
		var own := Board.bare(board)
		expect(Save.pack(board, own).is_empty() and Save.unpack(board, []).is_empty() and Save.unpack(board, null).is_empty(), "board %d: a bare board packs to nothing" % i)
		for _k in 40:
			own = Board.with(board, own, rng.randi_range(0, board["pins"].size() - 1), Vector2i(rng.randi_range(0, board["w"] - 1), rng.randi_range(0, board["h"] - 1)))
		var packed := Save.pack(board, own)
		expect(packed.size() == own.size() - board["home"].size(), "board %d: every square but those under the pins is packed" % i)
		expect(Board.clean(board, Save.unpack(board, packed)) == own, "board %d: packed and unpacked, the same paper lies there" % i)
		expect(Board.clean(board, Save.unpack(board, JSON.parse_string(JSON.stringify(packed)))) == own, "board %d: also after the way through a file" % i)
		var cleaned: Dictionary = Save.clean({"boards": {str(i): packed}})
		expect(Board.clean(board, Save.unpack(board, cleaned["boards"].get(str(i)))) == own, "board %d: and through clean()" % i)
		expect(Save.clean(cleaned) == cleaned, "board %d: cleaning twice changes nothing more" % i)


func test_round_trip() -> void:
	var d := Save.clean(_valid())
	expect(Save.write(d), "the save is written")
	expect(Save.read() == d, "what is written reads back the same")


func test_backup_round_trip() -> void:
	var d := _valid()
	var clean_copy := Save.clean(d)
	var text := Save.backup(d)
	expect(text.contains("Half Turn"), "a backup names its game in plain text")
	var back := Save.restore(text)
	expect(back == clean_copy, "a backup restores the same game")
	expect(back["finished"] == 5 and back["boards"].size() == 2 and back["done"]["8"] == 1 and back["board"] == 40, "what is done and every paper come back")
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


## The longest backup there can be: every board covered and done. It once grew past the limit of restore().
func test_backup_of_every_board() -> void:
	var d := Save.defaults()
	for i in Boards.count():
		d["boards"][str(i)] = Save.pack(Boards.all()[i], Boards.all()[i]["answer"])
		d["done"][str(i)] = 2
	d["finished"] = Boards.count()
	var text := Save.backup(d)
	expect(text.length() * 2 < Save.MAX_BYTES, "the longest backup is under half of what restore takes (%d)" % text.length())
	var back := Save.restore(text)
	expect(not back.is_empty() and back["boards"] == Save.clean(d)["boards"], "all %d boards come back" % Boards.count())
	expect(not back.is_empty() and back["done"] == d["done"], "all marks come back")
	Save.write(d)
	expect(Save.read()["done"].size() == Boards.count(), "the save file with every board is read again")
	Save.write(Save.defaults())


func test_restore_refuses_others() -> void:
	var state := Save.clean(_valid())
	expect(not Save.restore(JSON.stringify({"game": "Half Turn", "version": 1, "state": state})).is_empty(), "a backup of this game is taken")
	for other_game in ["Mind the Piano", "Wake the Cat", "half turn", "Half Turn ", ""]:
		var other := JSON.stringify({"game": other_game, "version": 1, "state": state})
		expect(Save.restore(other).is_empty(), "a backup of another game is refused: %s" % other_game)
	var newer := JSON.stringify({"game": "Half Turn", "version": 2, "state": state})
	expect(Save.restore(newer).is_empty(), "a backup of another version is refused")
	var no_state := JSON.stringify({"game": "Half Turn", "version": 1, "state": [1, 2]})
	expect(Save.restore(no_state).is_empty(), "a backup whose state is not a dictionary is refused")
	var no_game := JSON.stringify({"version": 1, "state": state})
	expect(Save.restore(no_game).is_empty(), "a backup without a game name is refused")
	expect(Save.restore("not json at all").is_empty(), "text that is not JSON is refused")
	expect(Save.restore("[1, 2, 3]").is_empty(), "a JSON list is refused")
	var huge := "{\"game\": \"Half Turn\", \"version\": 1, \"pad\": \"" + "x".repeat(Save.MAX_BYTES) + "\"}"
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
