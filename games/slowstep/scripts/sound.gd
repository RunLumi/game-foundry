extends Node
## The sound of a walk. Every clear step plucks the next note of a slow tune on five notes; the
## tune belongs to the picture. Own sounds (dev/make_sounds.py). Nothing sounds before a touch.

const PLUCK = preload("res://assets/sfx/pluck.wav")
const THUD = preload("res://assets/sfx/thud.wav")
const BELL = preload("res://assets/sfx/bell.wav")
const PAPER = preload("res://assets/sfx/paper.wav")
const VOICES: int = 6
## Half tones above the lowest note: D, E, F sharp, A, B over two octaves.
const LADDER: Array = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21]

var sound: bool = true
var vibration: bool = true
var last_played: String = ""
var _voices: Array[AudioStreamPlayer] = []
var _next: int = 0


func _ready() -> void:
    for i in range(VOICES):
        var voice := AudioStreamPlayer.new()
        add_child(voice)
        _voices.append(voice)


## The tune wanders by one or two rungs, so that neighbours always sound well together.
static func rung(seed_value: int, step: int) -> int:
    var at: int = 2 + posmod(seed_value, 5)
    var h: int = posmod(seed_value, 24) * 7919 + 17
    for i in range(step):
        h = posmod(h * 48271 + 11, 2147483647)
        at += [-2, -1, -1, 1, 1, 2][(h >> 8) % 6]
        if at < 0:
            at = -at
        if at >= LADDER.size():
            at = 2 * (LADDER.size() - 1) - at
    return at


func step(seed_value: int, index: int, outcome: String) -> void:
    match outcome:
        "clean":
            _play(PLUCK, pow(2.0, LADDER[rung(seed_value, index)] / 12.0), -5.0)
            _shake(14, 0.35)
        "loose":
            _play(PLUCK, pow(2.0, LADDER[rung(seed_value, index)] / 12.0) * 0.5, -13.0)
            _shake(10, 0.2)
        _:
            _play(THUD, 1.0, -4.0)
            _shake(34, 0.5)


func finish() -> void:
    _play(BELL, 1.0, -5.0)
    _shake(60, 0.6)


func page() -> void:
    _play(PAPER, 1.0, -12.0)


func _play(stream: AudioStream, pitch: float, volume: float) -> void:
    last_played = stream.resource_path.get_file().get_basename() if sound else ""
    if not sound:
        return
    var voice: AudioStreamPlayer = _voices[_next]
    _next = (_next + 1) % VOICES
    voice.stream = stream
    voice.pitch_scale = pitch
    voice.volume_db = volume
    voice.play()


func _shake(milliseconds: int, strength: float) -> void:
    if vibration:
        Input.vibrate_handheld(milliseconds, strength)
