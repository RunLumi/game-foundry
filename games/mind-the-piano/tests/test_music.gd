extends SceneTree
## The music (scripts/music.gd, scripts/stave.gd): a whole piece starts its ten phrases in order, each
## on the beat after the one before, and says when it has finished; stop() silences it and emits
## nothing more; the beats and seconds of stave.gd agree with data/score.json; opening another room,
## undo and a sheet's Back from the list of rooms stop the music. Time is stepped by hand, never waited
## for. Prints checks=N failures=M; exits 1 on any failure.

const Music = preload("res://scripts/music.gd")
const Stave = preload("res://scripts/stave.gd")
const Save = preload("res://scripts/save.gd")
const R = preload("res://scripts/rules.gd")
const Guide = preload("res://scripts/guide.gd")
const Display = preload("res://scripts/kit/display.gd")

const DT := 1.0 / 60.0

var checks := 0
var clock := 0.0  # the time the test has stepped to; the signal handlers read it
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("music test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	Save.write(Save.defaults())
	Display.clear_saved()
	test_score_agrees_with_stave()
	for piece in 6:
		await test_whole_piece_timing(piece)
	await test_stop_silences()
	await test_music_stops_with_the_page()
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_score_agrees_with_stave() -> void:
	var score := Stave.score()
	expect(score.size() == 6, "the score holds six pieces (%d)" % score.size())
	for p in score.size():
		var phrases: Array = score[p]["phrases"]
		expect(phrases.size() == R.PER_CHAPTER, "piece %d has ten phrases (%d)" % [p, phrases.size()])
		var bpm := float(score[p]["bpm"])
		for k in phrases.size():
			var beats := float(phrases[k]["beats"])
			expect(Stave.beats(p, k) == beats, "piece %d phrase %d: beats agree with the score" % [p, k])
			expect(absf(Stave.seconds(p, k) - beats * 60.0 / bpm) < 1e-9, "piece %d phrase %d: seconds are beats at the piece's tempo" % [p, k])
			expect(beats > 0.0, "piece %d phrase %d lasts a positive time" % [p, k])


## Steps the music by hand, one frame at a time, until it reports it has finished.
func test_whole_piece_timing(piece: int) -> void:
	var m := Music.new()
	root.add_child(m)
	await process_frame
	clock = 0.0
	var started: Array = []  # [time, piece, phrase]
	var finished_at: Array = []
	m.phrase_started.connect(func(p: int, k: int) -> void: started.append([clock, p, k]))
	m.finished.connect(func() -> void: finished_at.append(clock))
	var phrases: Array = range(R.PER_CHAPTER)
	m.play(piece, phrases)
	expect(m.playing, "piece %d: playing after play()" % piece)
	var total := 0.0
	var starts := []
	for k in R.PER_CHAPTER:
		starts.append(total)
		total += Stave.seconds(piece, k)
	var steps := 0
	while m.playing and steps < 100000:
		clock += DT
		m._process(DT)
		steps += 1
	expect(started.size() == R.PER_CHAPTER, "piece %d: %d phrases started, expected 10" % [piece, started.size()])
	for k in mini(started.size(), R.PER_CHAPTER):
		var e: Array = started[k]
		expect(e[1] == piece and e[2] == k, "piece %d: phrase %d starts in order (got %d, %d)" % [piece, k, e[1], e[2]])
		expect(e[0] >= starts[k] - 1e-6 and e[0] <= starts[k] + DT + 1e-6, "piece %d: phrase %d starts on its beat (%.3f, due %.3f)" % [piece, k, e[0], starts[k]])
	expect(finished_at.size() == 1, "piece %d: finished is emitted once (%d)" % [piece, finished_at.size()])
	if finished_at.size() == 1:
		expect(finished_at[0] >= total - 1e-6 and finished_at[0] <= total + DT + 1e-6, "piece %d: finished when the last phrase has sounded (%.3f, due %.3f)" % [piece, finished_at[0], total])
	expect(not m.playing and not m.is_processing(), "piece %d: stopped after finished" % piece)
	m.queue_free()
	await process_frame


## A stop in the middle: nothing more starts and finished is never emitted, even with frames running.
func test_stop_silences() -> void:
	var m := Music.new()
	root.add_child(m)
	await process_frame
	var starts: Array = []
	var finishes: Array = []
	m.phrase_started.connect(func(_p: int, _k: int) -> void: starts.append(1))
	m.finished.connect(func() -> void: finishes.append(1))
	m.play(0, range(R.PER_CHAPTER))
	var first_phrase := Stave.seconds(0, 0)
	clock = 0.0
	while clock < first_phrase + 0.2:
		clock += DT
		m._process(DT)
	expect(starts.size() == 2, "two phrases have started before the stop (%d)" % starts.size())
	m.stop()
	expect(not m.playing and not m.is_processing(), "stop() ends the music and its processing")
	expect(m._queue.is_empty(), "stop() drops the phrases still to come")
	for p in m._players:
		expect(not (p as AudioStreamPlayer).playing, "stop() silences every voice")
	var before := starts.size()
	for _f in 30:
		await process_frame
	expect(starts.size() == before and finishes.is_empty(), "after stop() no phrase starts and finished is not emitted")
	m.queue_free()
	await process_frame


## The page's own actions stop the music: another room, undo and Back from the list of rooms.
func test_music_stops_with_the_page() -> void:
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	for _i in 6:
		await process_frame
	app.instant = true
	app.music.play(0, [0, 1])
	expect(app.music.playing, "the music plays on the page")
	app.open_room(5, true)
	expect(not app.music.playing, "opening another room stops the music")
	var room: Dictionary = app.room
	var pos: PackedInt32Array = app.pos
	var moved := false
	for piece in pos.size():
		var reach := R.reach(room, pos, piece)
		if reach.size() > 0:
			app.move(piece, reach[0])
			moved = true
			break
	expect(moved, "room 5 has a move to undo")
	app.music.play(0, [0])
	app.on_undo()
	expect(not app.music.playing, "undo stops the music")
	app.sheets.open_rooms()
	app.music.play(0, [0, 1])
	expect(app.sheets.back(), "Back closes the list of rooms")
	expect(not app.music.playing, "Back from the list of rooms stops the music")
	app.queue_free()
	await process_frame
