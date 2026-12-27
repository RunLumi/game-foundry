extends SceneTree
## Both games keep their own place: letters, puzzle, printed list and coach survive changes between
## Codewords and Cryptograms, a new scene instance, the version 1.0.1 save, and damaged saves, which
## load without error and leave a playable puzzle.

const R = preload("res://scripts/rules.gd")
const Games = preload("res://scripts/games.gd")
const SaveFile = preload("res://scripts/save_file.gd")
const MAIN := "res://scenes/main.tscn"
const CLEAN_FILES := ["user://playtest_v1.json", "user://playtest_v1.json.tmp", "user://display.json",
	"user://feedback.json", "user://foundry_review_gate.json"]

var checks := 0
var failures := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _clean() -> void:
	for path in CLEAN_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	var watchdog := create_timer(240.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: keep watchdog")
		quit(1))
	call_deferred("_run")


func _open() -> Node:
	var scene = load(MAIN).instantiate()
	scene.instant = true
	root.add_child(scene)
	await process_frame
	return scene


func _write_save(text: String) -> void:
	var f := FileAccess.open(SaveFile.PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()


## Fills the next k open numbers with their right letters, in reading order.
func _play(scene: Node, k: int) -> void:
	for i in k:
		var p: Dictionary = scene.puzzle()
		var q: int = R.next_square(p, scene.a, scene.square)
		if q < 0:
			return
		var n: int = p["codes"][q]
		scene.choose(n)
		scene.put(p["answer"][n])


func _snap(scene: Node) -> Dictionary:
	return {"a": scene.a.duplicate(), "index": scene.index, "solved": scene.solved.duplicate(),
		"coach": scene.coach_step, "game": scene.game_id}


func _same(scene: Node, s: Dictionary, label: String) -> void:
	check(scene.game_id == s["game"], "%s: the game is kept" % label)
	check(scene.index == s["index"], "%s: the puzzle is kept (%d, want %d)" % [label, scene.index, s["index"]])
	check(scene.a == s["a"], "%s: the letters are kept" % label)
	check(scene.solved == s["solved"], "%s: the printed list is kept" % label)
	check(scene.coach_step == s["coach"], "%s: the coach is kept" % label)


func _run() -> void:
	_clean()
	var scene := await _open()
	# Codewords: print level 0, then play three letters in level 3.
	scene.level(0)
	var p0: Dictionary = R.LEVELS[0]
	for n in range(1, 27):
		if p0["answer"][n] != "" and not n in p0["givens"]:
			scene.choose(n)
			scene.put(p0["answer"][n])
	check(scene.solved.has(0), "level 0 is printed")
	scene.level(3)
	_play(scene, 3)
	var cw := _snap(scene)
	check(cw["a"] != R.blank(R.LEVELS[3]), "codewords letters were typed")

	# Cryptograms: play five letters in saying 5.
	scene.change_game(Games.CRYPTOGRAM)
	check(scene.game_id == Games.CRYPTOGRAM, "switched to cryptograms")
	scene.level(5)
	_play(scene, 5)
	var cg := _snap(scene)
	check(cg["a"] != R.blank(scene.puzzle()), "cryptogram letters were typed")

	# Back and forth, each time both come back as they were left.
	for round in 2:
		scene.change_game(Games.CODEWORD)
		_same(scene, cw, "round %d, back to codewords" % round)
		scene.change_game(Games.CRYPTOGRAM)
		_same(scene, cg, "round %d, back to cryptograms" % round)

	# A new scene instance loads both the same.
	scene.persist()
	scene.queue_free()
	await process_frame
	scene = await _open()
	_same(scene, cg, "new instance on cryptograms")
	scene.change_game(Games.CODEWORD)
	_same(scene, cw, "new instance, codewords")
	scene.persist()
	scene.queue_free()
	await process_frame

	# A version 1.0.1 save, exactly as that version wrote it.
	_clean()
	var p2: Dictionary = R.LEVELS[2]
	var board: Array = R.blank(p2)
	for n in range(1, 27):
		if n in p2["codes"] and not n in p2["givens"] and p2["answer"][n] != "":
			board[n] = p2["answer"][n]
			break
	_write_save(JSON.stringify({"version": 1, "state": {"level": 2, "a": board, "boards": {"2": board},
		"solved": [0, 1], "coach": 3, "reduced_motion": true}}))
	scene = await _open()
	check(scene.game_id == Games.CODEWORD, "1.0.1 save opens codewords")
	check(scene.index == 2, "1.0.1 save keeps level 2")
	check(scene.a == board, "1.0.1 save keeps the letters")
	check(scene.solved == [0, 1], "1.0.1 save keeps the printed list")
	check(scene.coach_step == 3, "1.0.1 save keeps the coach")
	check(scene.reduced_motion == true, "1.0.1 save keeps reduced motion")
	check(scene.boards.has("2"), "1.0.1 save keeps the board of level 2")
	scene.queue_free()
	await process_frame

	# Damaged saves: each loads without an error and leaves a playable puzzle.
	var damaged := [
		'{"version":1,"state":{"level":"two","a":"nope","boards":[1,2],"solved":"all","coach":"x","reduced_motion":"yes","game":5,"lang":7}}',
		'{"version":1,"state":{"level":999,"a":[],"boards":{},"solved":[],"coach":3}}',
		'{"version":1,"state":{"level":-1,"coach":-4}}',
		'{"version":1,"state":{"level":"NaN","a":["NaN"],"coach":"NaN"}}',
		'{"version":1,"state":{"level":1,"boards":{"0":"x","1":[1,2],"x":[],"-1":[]}}}',
		'{"version":1,"state":{"level":1,"solved":["a","b",0.5,null,-3,999]}}',
		'{"version":1,"state":{"level":2,"a":["",',
		'{"version":1,"state":{"level":1,"cryptogram":"oops","game":"cryptogram"}}',
		'{"version":1,"state":{"lang":"xx-Nope","level":0}}',
		'{"version":1,"state":{"level":3,"game":"cryptogram","cryptogram":{"level":999,"a":[1,2,3],"boards":{"0":5},"solved":[1000]}}}',
		'{"version":1,"state":{"level":NaN}}',
		'{"version":1,"state":{"game":"nonsense","level":4,"reduced_motion":null}}',
	]
	for i in damaged.size():
		_clean()
		_write_save(damaged[i])
		scene = await _open()
		var label := "damaged save %d" % i
		var p: Dictionary = scene.puzzle()
		check(p.has("codes"), "%s: a puzzle is open" % label)
		check(scene.a.size() == 27 and R.valid(p, scene.a), "%s: the letters are valid" % label)
		check(scene.index >= 0 and scene.index < Games.count(scene.game_id), "%s: the puzzle index is in range" % label)
		var q: int = R.next_square(p, scene.a, -1)
		check(q >= 0 or R.complete(p, scene.a), "%s: an open square exists" % label)
		if q >= 0:
			var n: int = p["codes"][q]
			scene.choose(n)
			scene.put(p["answer"][n])
			check(scene.a[n] == p["answer"][n], "%s: a letter can be typed" % label)
		scene.queue_free()
		await process_frame

	_clean()
	print("games keep checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
