extends SceneTree
## Languages, part c (see locale_gate.gd).


func _initialize() -> void:
    (func() -> void: await load("res://tests/locale_gate.gd").new().run(self, 2, 4)).call_deferred()
