extends SceneTree
## Languages, part b (see locale_gate.gd).


func _initialize() -> void:
    (func() -> void: await load("res://tests/locale_gate.gd").new().run(self, 1, 4)).call_deferred()
