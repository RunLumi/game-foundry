extends SceneTree
## The score (data/score.json) and the recordings (assets/music/bar_<piece>_<phrase>.mp3): six pieces of
## ten phrases, note starts and lengths that fill each phrase's beats exactly, note names that are a
## pitch or a rest, and one recording per phrase that lasts beats * 60 / bpm plus the 1.6 s tail.
## Prints checks=N failures=M; exits 1 on any failure.

const SCORE := "res://data/score.json"
const NAME_PATTERN := "^[A-G]#?[3-6]$"
const EPS := 0.0001
const TOLERANCE := 0.3
const TAIL := 1.6

var checks := 0
var failures := 0


func _initialize() -> void:
	var started: int = Time.get_ticks_msec()
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(SCORE))
	if not raw is Array:
		print("FAIL: score.json does not parse to an array")
		quit(1)
		return
	var pieces: Array = raw
	expect(pieces.size() == 6, "six pieces, got %d" % pieces.size())
	var re: RegEx = RegEx.new()
	re.compile(NAME_PATTERN)
	for p in pieces.size():
		var piece: Dictionary = pieces[p]
		var phrases: Array = piece["phrases"]
		expect(phrases.size() == 10, "piece %d has ten phrases, got %d" % [p, phrases.size()])
		for j in phrases.size():
			var phrase: Dictionary = phrases[j]
			var beats: float = phrase["beats"]
			var notes: Array = phrase["notes"]
			var at := 0.0
			var contiguous := not notes.is_empty()
			for n in notes:
				var start: float = n[0]
				var length: float = n[1]
				var note_name: String = n[2]
				contiguous = contiguous and absf(start - at) < EPS and length > 0.0
				at = start + length
				expect(note_name == "" or re.search(note_name) != null,
					"piece %d phrase %d: note name %s is a pitch or a rest" % [p, j, note_name])
			expect(contiguous, "piece %d phrase %d: note starts and lengths follow on from 0 with no gap or overlap" % [p, j])
			expect(absf(at - beats) < EPS, "piece %d phrase %d: the notes fill %.2f beats, got %.2f" % [p, j, beats, at])
	for p in pieces.size():
		var piece: Dictionary = pieces[p]
		var bpm: float = piece["bpm"]
		var phrases: Array = piece["phrases"]
		for j in phrases.size():
			var phrase: Dictionary = phrases[j]
			var path := "res://assets/music/bar_%d_%d.mp3" % [p, j]
			expect(ResourceLoader.exists(path), "%s exists after import" % path)
			var stream: AudioStream = load(path) as AudioStream
			if stream == null:
				expect(false, "%s loads as audio" % path)
				continue
			var want: float = float(phrase["beats"]) * 60.0 / bpm + TAIL
			var got: float = stream.get_length()
			expect(absf(got - want) <= TOLERANCE,
				"%s lasts %.2f s, expected %.2f s" % [path, got, want])
	print("run_ms=%d" % (Time.get_ticks_msec() - started))
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)
