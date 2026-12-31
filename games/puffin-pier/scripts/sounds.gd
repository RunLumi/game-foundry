extends Node
## The sounds of the table: puck on bird, rail, post and bell, louder for a harder hit, and the pulse
## felt with it. Files are made by tools/make_sounds.py. Sound and Vibration are the kit's switches.

const Feedback = preload("res://scripts/kit/feedback.gd")
const NAMES := ["hit", "rail", "post", "bell", "horn"]
const GAP_MS := 28

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}
var _ring := 0


func _ready() -> void:
	for _i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


## `force` is 0..1.
func play(what: String, force: float) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_last.get(what, -1000)) < GAP_MS:
		return
	_last[what] = now
	Feedback.load_settings()
	if Feedback.haptics_on and what in ["hit", "bell"] and force > 0.12 and (OS.has_feature("ios") or OS.has_feature("android")):
		Input.vibrate_handheld(8 + int(12.0 * force), 0.25 + 0.5 * force)
	if not Feedback.sound_on or DisplayServer.get_name() == "headless":
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = load("res://assets/table/%s.wav" % what)
	p.volume_db = lerpf(-20.0, 0.0, sqrt(clampf(force, 0.0, 1.0)))
	p.pitch_scale = 1.0 + 0.05 * (_next % 3 - 1)
	if what == "bell":  # bells climb a five-note scale
		_ring = (_ring + 1) % 5
		p.pitch_scale = pow(2.0, [0, 2, 4, 7, 9][_ring] / 12.0)
	p.play()
