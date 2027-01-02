extends "res://tests/monkey.gd"


func run() -> void:
    await monkey(Vector2i(896, 414), 405)
    finish("monkey sideways")
