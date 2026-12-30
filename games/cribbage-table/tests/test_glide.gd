extends SceneTree
## A card that glides to a place where it lies larger never sticks out of the table on the way.
## Measured in the frame of the move, so the speed of the machine does not matter.
const Display = preload("res://scripts/kit/display.gd")
const SCREENS := ["deal", "throw", "mid", "show", "counted", "last"]
const ROUNDS := 12
## Taller screens make larger cards, so the rows are at their widest there.
const SIZES := [Vector2i(375, 667), Vector2i(375, 740), Vector2i(414, 896), Vector2i(375, 860), Vector2i(375, 940), Vector2i(375, 1020)]
## The crib is a fanned pile: its fourth card lies 3 x 1.2 px beside the first, 2 px from the edge.
const PILE_FAN := 3.0 * 1.2 - 2.0
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(quit.bind(1))  # watchdog
	call_deferred("_run")


func _run() -> void:
	Display.clear_saved()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for size: Vector2i in SIZES:
		root.size = size
		for i in 6:
			await process_frame
		for m in SCREENS:
			scene.sheets.close_sheets()
			scene.qa_mode(m)
			await process_frame
			_check(scene, "%dx%d %s" % [size.x, size.y, m])
			if m == "mid":  # the deal is random: look at the crib on both sides
				for owner in [0, 1]:
					scene.dealer = owner
					scene.layout.place_all()
					_check(scene, "%dx%d %s, crib of %d" % [size.x, size.y, m, owner])
		for i in ROUNDS:
			_grow_at_the_edge(scene, "%dx%d round %d" % [size.x, size.y, i], i)
	print("test_glide: %d checks, %d failures" % [checks, failures])
	Display.clear_saved()
	quit(1 if failures > 0 else 0)


## A small card at the right edge moves left and becomes larger.
func _grow_at_the_edge(scene: Node, where: String, c: int) -> void:
	var table: Object = scene.layout
	var wide: float = table.tw()
	var small := Vector2(28, 40)
	table.snap = true
	table._apply_card(c, {"pos": Vector2(wide - small.x, 20.0), "size": small})
	table.snap = false
	table._apply_card(c, {"pos": Vector2(20.0, 20.0), "size": Vector2(70.0 + c, 98.0)})
	_check_card(scene, c, where)


func _check(scene: Node, where: String) -> void:
	for c in scene.faces:
		if scene.faces[c].visible:
			_check_card(scene, c, where)


func _check_card(scene: Node, c: int, where: String) -> void:
	var f: Control = scene.faces[c]
	expect(f.position.x >= -0.1 and f.position.x + f.size.x <= scene.table.size.x + PILE_FAN + 0.1,
		"%s: card %d lies on the table (x %.0f..%.0f of %.0f)" % [where, c, f.position.x, f.position.x + f.size.x, scene.table.size.x])
