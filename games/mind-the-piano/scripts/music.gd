extends Node
## Plays the phrases of assets/music/ (one file each). A whole piece is its phrases, each started on
## the beat after the one before, so the last notes ring on. Follows the Sound switch.

signal phrase_started(piece: int, phrase: int)
signal finished

const Stave = preload("res://scripts/stave.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const VOICES := 3

var _players: Array = []
var _next := 0
var _queue: Array = []  # [piece, phrase] still to come
var _wait := 0.0
var playing := false


func _ready() -> void:
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	set_process(false)


static func path(piece: int, phrase: int) -> String:
	return "res://assets/music/bar_%d_%d.mp3" % [piece, phrase]


func play(piece: int, phrases: Array) -> void:
	stop()
	for i in phrases:
		_queue.append([piece, i])
	playing = not _queue.is_empty()
	set_process(playing)
	if playing:
		_start()


func _start() -> void:
	var now: Array = _queue.pop_front()
	_wait = Stave.seconds(now[0], now[1])
	Feedback.load_settings()
	if Feedback.sound_on and DisplayServer.get_name() != "headless":
		var p: AudioStreamPlayer = _players[_next % VOICES]
		_next += 1
		p.stream = load(path(now[0], now[1]))
		p.play()
	phrase_started.emit(now[0], now[1])


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	if _queue.is_empty():
		playing = false
		set_process(false)
		finished.emit()
		return
	var over := _wait
	_start()
	_wait += over


func stop() -> void:
	_queue = []
	playing = false
	set_process(false)
	for p in _players:
		p.stop()
