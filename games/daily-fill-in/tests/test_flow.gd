extends SceneTree
## Playing through the real scene: the first paper with its guide, choosing places, clashes, used words, rubbing out,
## undo under stress, hints that lead to the end, finishing, the next paper, leaving and coming back, a real finger.

const Check = preload("res://tests/check.gd")
const Save = preload("res://scripts/save.gd")
const Rules = preload("res://scripts/rules.gd")
const Papers = preload("res://scripts/papers.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Display = preload("res://scripts/kit/display.gd")

var t := Check.new()
var app = null


func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void:
		print("FAIL: watchdog")
		quit(1))
	_run.call_deferred()


func _open() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	for _k in 5:
		await process_frame


func _close() -> void:
	app.queue_free()
	await process_frame


func _run() -> void:
	Display.clear_saved()
	for f in [Save.PATH, Save.OLD_PATH, "user://foundry_review_gate.json"]:  # the review request counts papers, too
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	root.size = Vector2i(390, 844)
	await _open()
	first_paper()
	places()
	words_and_rubber()
	undo_stress()
	hints()
	finishing()
	the_next_paper()
	await coming_back()
	await a_real_finger()
	random_play()
	await small_things()
	first_start()
	await _close()
	Save.write(Save.defaults())
	t.finish(self, "flow")


## The guide moves on with what the player does, and the first paper needs four words.
func first_paper() -> void:
	t.that(app.paper["id"] == "en:5:0" and app.data["coach"] == 0, "the first launch opens the first paper with the guide")
	t.that(app.sentence.text.begins_with("Tap a word"), "first: %s" % app.sentence.text)
	app.put(app.paper["answer"][app.chosen])
	t.that(app.data["coach"] == 1 and app.sentence.text.begins_with("Where two"), "a word moves the guide on")
	app.tap_cell(app.paper["slots"][1][0])
	t.that(app.data["coach"] == 2, "a square moves the guide on")
	t.that(app.paper["start"] >= 0, "and it has a printed word, as the help says")
	QaStage.play(app, 9)
	t.that(app.over and app.data["coach"] == 3, "a few words finish the first paper and the guide")
	t.that(app.data["done"]["en:5:0"] == 2 and app.data["finished"] == 1 and not app.data["pages"].has("en:5:0"), "finished alone, counted once")


func places() -> void:
	QaStage.show(app, "en:9:10", 0)
	var p: Dictionary = app.paper
	var cross: Array = Rules.crossings(p, 0)[0]
	var cell: int = p["slots"][0][cross[1]]
	app._choose(0)
	app.tap_cell(cell)
	t.that(app.chosen == cross[0], "a tap on the chosen place's square takes the one that crosses")
	app.tap_cell(cell)
	t.that(app.chosen == 0, "and back")
	t.that(app.length == p["slots"][0].size() and app.view.chosen == p["slots"][0], "the list and the marker follow")
	for k in p["slots"].size():
		app.step(1)
	t.that(app.chosen == 0, "the arrows go round all places")
	for n in app.list.lengths():
		app.choose_length(n)
		t.that(p["slots"][app.chosen].size() == n and app.length == n, "the tab %d finds a place" % n)
		var shown: Array = app.list.words.keys().map(func(w: int) -> String: return p["words"][w])
		t.that(shown.all(func(w: String) -> bool: return w.length() == n) and shown.size() == p["words"].filter(func(w: String) -> bool: return w.length() == n).size(), "the list holds all words of %d" % n)


func words_and_rubber() -> void:
	QaStage.show(app, "en:9:24", 0)
	var p: Dictionary = app.paper
	app._choose(p["start"])
	app.put(range(p["words"].size()).filter(func(w: int) -> bool: return not w in app.placed)[0])
	t.that(app.said == "printed" and app.placed == Rules.blank(p), "a printed word cannot be replaced")
	app.rub_out()
	t.that(app.placed == Rules.blank(p), "nor rubbed out")
	QaStage.play(app, 3)
	var before: Array = app.placed.duplicate()
	var clashed := false
	for i in app.placed.size():
		if app.placed[i] >= 0:
			continue
		app._choose(i)
		for w in p["words"].size():
			if p["words"][w].length() == app.length and not w in app.placed and not w in app.fitting():
				app.put(w)
				t.that(app.said == "clash" and app.placed == before and app.sentence.text.contains(p["words"][w]), "a word that clashes stays in the list: %s" % app.sentence.text)
				clashed = true
				break
		if clashed:
			break
	t.that(clashed, "a clash was tried")
	var at := range(before.size()).filter(func(i: int) -> bool: return before[i] >= 0 and i != p["start"])[0] as int
	app.put(before[at])
	t.that(app.chosen == at and app.placed == before, "a used word shows where it stands")
	app.rub_out()
	t.that(app.placed[at] == -1, "the rubber takes it out")
	app.undo()
	t.that(app.placed == before and app.chosen == at, "undo brings it back")
	app.begin_again()
	t.that(app.placed == Rules.blank(p) and not app.data["pages"].has(p["id"]), "a clean page")
	app.undo()
	t.that(app.placed == before, "undo takes back beginning again")


## Random words, rubbings and undos on four papers; undoing everything gives the clean page.
func undo_stress() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270101
	for id in ["3", "en:5:4", "num:7:9", "en:11:20"]:
		QaStage.show(app, id, 0)
		var steps: Array = [app.placed.duplicate()]
		for _k in 400:
			if app.over:
				break
			match rng.randi() % 6:
				0:
					app.rub_out()
				1:
					app.undo()
				2:
					app.step(rng.randi_range(1, 7))
				_:
					var fit: Array = app.fitting().filter(func(w: int) -> bool: return not w in app.placed)
					if not fit.is_empty():
						app.put(fit[rng.randi() % fit.size()])
			t.that(not Rules.letters(app.paper, app.placed).is_empty() and app.letters == Rules.letters(app.paper, app.placed), "%s: the page never contradicts itself" % id)
		if app.over:
			continue
		while not app.history.is_empty():
			app.undo()
		t.that(app.placed == steps[0], "%s: undoing everything gives the clean page" % id)


func hints() -> void:
	for id in ["en:7:30", "num:9:50", "en:11:45"]:
		QaStage.show(app, id, 0)
		for _k in 200:
			if app.over:
				break
			app.on_hint()
			t.that(app.hint["level"] == 0 and app.view.circled == app.paper["slots"][app.hint["slot"]], "%s: first it says where" % id)
			t.that(not app.sentence.text.contains(app.paper["words"][app.hint["word"]]), "%s: and not which word" % id)
			var before: Array = app.placed.duplicate()
			app.on_hint()
			t.that(app.hint["level"] == 1 and app.sentence.text.contains(app.paper["words"][app.hint["word"]]), "%s: then which word" % id)
			t.that(app.placed == before, "%s: a hint never writes" % id)
			app.put(app.hint["word"])
		t.that(app.over and app.data["done"][id] == 1, "%s: finished with hints, and marked so" % id)
	# a wrong word that fits is found
	QaStage.show(app, "num:9:24", 2)
	var found := false
	for i in app.placed.size():
		if found or app.placed[i] >= 0:
			continue
		app._choose(i)
		for w in app.fitting():
			if w != app.paper["answer"][i]:
				app.put(w)
				app.on_hint()
				t.that(app.hint["kind"] == "wrong" and app.hint["slot"] == i, "the hint names the word that is in the wrong place")
				found = true
				break
	t.that(found, "a wrong word was tried")


func finishing() -> void:
	QaStage.show(app, "en:7:5", 99)
	t.that(app.over and app.end_row.visible and not app.list_row.visible and app.view.stamped, "a finished paper is stamped and the list goes")
	var n: int = app.data["finished"]
	app.put(0)
	app.rub_out()
	app.undo()
	app.on_hint()
	app.step(1)
	app.tap_cell(0)
	t.that(app.over and app.data["finished"] == n, "a finished paper does not change")
	app.begin_again()
	t.that(not app.over and app.placed == Rules.blank(app.paper) and app.data["done"]["en:7:5"] == 2, "it can be done again and stays finished")
	app.undo()
	t.that(app.over and app.view.stamped and not app.data["steps"].has("en:7:5"), "undo takes back even beginning a finished paper again")
	app.begin_again()
	app.on_hint()
	QaStage.play(app, 99)
	t.that(app.data["done"]["en:7:5"] == 2, "a second time with a hint does not take the dot away")


func the_next_paper() -> void:
	QaStage.show(app, "en:7:39", 99)
	app.next_paper()
	t.that(app.paper["id"] == "en:7:0", "after the last paper of a book, the first that is open (%s)" % app.paper["id"])
	for id in Papers.book("en", 7):
		app.data["done"][id] = 2
	app.open_paper("en:7:3")
	t.that(app.over, "a finished paper opens finished")
	app.next_paper()
	t.that(app.paper["id"] == "en:9:0", "after a finished book, the next size")
	var days := Papers.recent("en", Papers.today(), 5)
	app.open_paper(days[1])
	QaStage.play(app, 99)
	app.next_paper()
	t.that(app.paper["id"] == days[0], "after an older daily paper, today's")
	t.that(app.place.text == "Today's paper", "today's paper is called so")
	QaStage.play(app, 99)
	t.that(app.after.text.begins_with("Tomorrow"), "and then tomorrow's")
	app.next_paper()
	t.that(app.paper["id"] == days[2], "then the last one not finished")


func coming_back() -> void:
	QaStage.show(app, "num:11:7", 6)
	var placed: Array = app.placed.duplicate()
	app.open_paper("en:9:3")
	QaStage.play(app, 2)
	app.open_paper("num:11:7")
	t.that(app.placed == placed, "another paper does not touch this one")
	t.that(app.history.size() == 6, "nor what undo takes back")
	app._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await _close()
	await _open()
	t.that(app.paper["id"] == "num:11:7" and app.placed == placed and not app.over, "after a restart the paper is as it was left")
	t.that(app.data["pages"].has("en:9:3"), "and so is the other")
	for _k in 6:
		app.undo()
	t.that(app.placed == Rules.blank(app.paper), "undo still takes back every step after the restart")
	QaStage.show(app, "num:11:7", 6)
	await _close()
	await _open()
	t.that(app.sentence.text == "Your page is as you left it.", "and the game says so")


## Real presses through the window, on a square and on a word.
func a_real_finger() -> void:
	QaStage.show(app, "en:9:10", 0)
	for _k in 4:
		await process_frame
	var slot: int = range(app.placed.size()).filter(func(i: int) -> bool: return app.placed[i] < 0 and i != app.chosen)[2]
	var cells: Array = app.paper["slots"][slot]
	var alone: Array = cells.filter(func(c: int) -> bool: return app.paper["slots"].filter(func(s: Array) -> bool: return c in s).size() == 1)
	await _press(app.view.global_position + app.view.rect_of(alone[0]).get_center())
	t.that(app.chosen == slot, "a finger on a square chooses its place")
	var w: int = app.paper["answer"][slot]
	await _press((app.list.words[w] as Button).get_global_rect().get_center())
	t.that(app.placed[slot] == w, "a finger on a word writes it")


func _press(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = root.get_final_transform() * at
		e.global_position = e.position
		root.push_input(e)
		await process_frame


## A player who writes only words that fit, rubs out when stuck, and never reads a hint does no harm.
func random_play() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	QaStage.show(app, "en:9:40", 0)
	for _k in 600:
		if app.over:
			app.next_paper()
		app.tap_cell(rng.randi() % app.paper["grid"].length())
		var fit: Array = app.fitting()
		if fit.is_empty():
			app.rub_out()
		else:
			app.put(fit[rng.randi() % fit.size()])
		if rng.randi() % 9 == 0:
			app.toggle_fits()
	t.that(Save.read()["open"] == app.paper["id"], "600 random moves later the save is whole")


## The guide ends for somebody who only taps words; the stamp keeps its day; the newspaper button shows a waiting paper.
func small_things() -> void:
	QaStage.show(app, "en:9:10", 0)
	app.data["coach"] = 0
	QaStage.play(app, 3)
	t.that(app.data["coach"] == Save.COACH_STEPS, "three words end the guide")
	QaStage.show(app, "en:7:6", 99)
	app.data["when"]["en:7:6"] = Papers.FIRST_DAY
	app.rebuild()
	t.that(app.view.stamp != "", "the stamp keeps its day when the screen is built anew")
	t.that(app.papers_btn.fresh, "today's paper waits")
	app.open_paper(Papers.of_day("en", Papers.today()))
	QaStage.play(app, 99)
	t.that(not app.papers_btn.fresh, "and no longer when it is done")
	# keys: the focus stays in the list when the list is made anew
	QaStage.show(app, "en:9:10", 0)
	app.using_keys = true
	for _k in 8:
		var s: Dictionary = Rules.advice(app.paper, app.placed, app.chosen)
		app._choose(s["slot"])
		app.render()
		(app.list.words[s["word"]] as Button).grab_focus()
		(app.list.words[s["word"]] as Button).pressed.emit()
		await process_frame
		var at := root.gui_get_focus_owner()
		t.that(at != null and app.list.is_ancestor_of(at), "keys: the focus stays in the list")
	app.using_keys = false


func first_start() -> void:
	for pair in [["de_AT", "de:5:0"], ["en", "en:5:0"], ["pt_BR", "pt:5:0"], ["ja", "num:5:0"], ["es_MX", "es:5:0"]]:
		t.that(app.first_start(pair[0])["open"] == pair[1], "%s begins with %s" % pair)
