extends SceneTree
## "Your eye" (eye_log.gd, eye_view.gd, the eye sheet): what the page may claim, which cuts count,
## and the sign of the drawn lean. Cuts are made on the real scene; the eye log is the only file read.

const EyeLog = preload("res://scripts/eye_log.gd")
const EyeView = preload("res://scripts/eye_view.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")
const Factory = preload("res://scripts/shape_factory.gd")
const Model = preload("res://scripts/game_state.gd")
const Save = preload("res://scripts/local_store.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")

## One entry per side: the angle and the share of piece A that gives a lean of +/-2 points.
## Flat lines: angle 0, piece A is the lower piece. Steep lines: angle 90, piece A is the left piece.
const SIDES := {
	"lower": {"angle": 0.0, "percent": 52.0},
	"upper": {"angle": 0.0, "percent": 48.0},
	"right": {"angle": 90.0, "percent": 48.0},
	"left": {"angle": 90.0, "percent": 52.0},
}
const CLAIMS := ["comes out larger", "leans to neither"]

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("eye page watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	EyeLog.clear_all()
	HintLog.clear_all()
	Milestones.clear_all()
	Daily.clear_all()
	DailyBoard.clear_all()
	for path in [Save.SAVE_PATH, Save.SAVE_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _new_scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(4):
		await process_frame
	return scene


func _drop_scene(scene: Node) -> void:
	scene.queue_free()
	await process_frame


## Writes `count` cuts that all lean the same way, each with its own key.
func _write_lean(side: String, count: int, tag: String) -> void:
	var spec: Dictionary = SIDES[side]
	for i in count:
		EyeLog.add(EyeLog.entry("%s-%s-%d" % [tag, side, i], float(spec["percent"]), float(spec["angle"])))


## Every visible label text on the open eye sheet.
func _eye_texts(scene: Node) -> Array:
	var texts: Array = []
	for node in scene.sheets.sheet_layer.find_children("*", "Label", true, false):
		texts.append((node as Label).text)
	return texts


func _sentence(side: String, value: String) -> String:
	return I18n.t(Words.LEANS[side]) % value


func _check_lean_sentences(scene: Node) -> void:
	for side in SIDES:
		EyeLog.clear_all()
		_write_lean(side, 10, "lean")
		scene.sheets.open_eye()
		expect(_eye_texts(scene).has(_sentence(side, "2.0")),
			"ten cuts leaning %s: the page says so (%s)" % [side, _sentence(side, "2.0")])
		scene.sheets.close_all()


func _check_no_claim_below_ten(scene: Node) -> void:
	for side in SIDES:
		EyeLog.clear_all()
		_write_lean(side, 9, "few")
		scene.sheets.open_eye()
		var texts := _eye_texts(scene)
		var claims: Array = []
		for text in texts:
			for word in CLAIMS:
				if str(text).contains(word):
					claims.append(str(text))
		expect(claims.is_empty(), "nine %s cuts: no lean is claimed (%s)" % [side, ", ".join(claims)])
		scene.sheets.close_all()
	EyeLog.clear_all()


func _check_eye_view_sign() -> void:
	expect(EyeView.place(2.0, 10.0) < 0.0, "a larger lower piece (+2) draws the seam above the middle")
	expect(EyeView.place(-2.0, 10.0) > 0.0, "a larger upper piece (-2) draws the seam below the middle")
	expect(is_zero_approx(EyeView.place(0.0, 10.0)), "an even cut is drawn in the middle")
	expect(is_equal_approx(EyeView.place(50.0, 10.0), -10.0), "a far miss is clamped at the paper's edge")


## Cut the reference solution of `level` on the page, once.
func _reference_cut(scene: Node, level: int) -> void:
	var reference: Dictionary = Factory.reference_solution(level)
	scene.board.angle_degrees = reference["angle"]
	scene.board.offset = reference["offset"]
	scene._cut_shape()


func _check_what_counts() -> void:
	EyeLog.clear_all()
	HintLog.clear_all()
	var scene := await _new_scene()
	expect(EyeLog.read().size() == 0, "no cuts recorded at the start")
	_reference_cut(scene, 0)
	expect(EyeLog.read().size() == 1, "the first cut of board 1 adds exactly one")
	scene._retry_shape()
	_reference_cut(scene, 0)
	expect(EyeLog.read().size() == 1, "a retry of board 1 adds nothing")
	scene.open_level(0)
	_reference_cut(scene, 0)
	expect(EyeLog.read().size() == 1, "a replay of a passed board adds nothing")
	scene.open_level(1)
	scene.hint_button.pressed.emit()
	scene.hint_button.pressed.emit()
	_reference_cut(scene, 1)
	expect(EyeLog.read().size() == 1, "a cut after a hint adds nothing")
	await _drop_scene(scene)


func _check_one_per_round() -> void:
	EyeLog.clear_all()
	HintLog.clear_all()
	var scene := await _new_scene()
	scene._switch_mode("daily")
	for round in range(Model.DAILY_ROUNDS):
		var before := EyeLog.read().size()
		scene.board.angle_degrees = 0.0
		scene.board.offset = 0.0
		scene._cut_shape()
		expect(EyeLog.read().size() == before + 1, "the first cut of daily round %d adds exactly one" % (round + 1))
		if round < Model.DAILY_ROUNDS - 1:
			scene._next_shape()
	scene._switch_mode("practice")
	for shape in 3:
		var before := EyeLog.read().size()
		scene.board.angle_degrees = 0.0
		scene.board.offset = 0.0
		scene._cut_shape()
		expect(EyeLog.read().size() == before + 1, "the first cut of practice shape %d adds exactly one" % (shape + 1))
		scene._retry_shape()
		scene._cut_shape()
		expect(EyeLog.read().size() == before + 1, "a retry of practice shape %d adds nothing" % (shape + 1))
		scene._next_shape()
	await _drop_scene(scene)


func _check_hint_across_restart() -> void:
	EyeLog.clear_all()
	HintLog.clear_all()
	var scene := await _new_scene()
	scene.state["level_best"][0] = 0.0
	scene.state["level_best"][1] = 0.0
	scene.open_level(2)
	scene.hint_button.pressed.emit()
	expect(str(scene.state.get("hinted", "")) == "level-3", "the first Hint press marks the shape (state hinted)")
	await _drop_scene(scene)
	scene = await _new_scene()
	expect(scene.state["level_index"] == 2, "the board survives a restart")
	_reference_cut(scene, 2)
	expect(EyeLog.read().size() == 0, "a shape hinted before a restart is still left out after it")
	await _drop_scene(scene)


func _run() -> void:
	_clean()
	var scene := await _new_scene()
	_check_eye_view_sign()
	_check_lean_sentences(scene)
	_check_no_claim_below_ten(scene)
	await _drop_scene(scene)
	await _check_what_counts()
	await _check_one_per_round()
	await _check_hint_across_restart()
	_clean()
	print("eye page checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
