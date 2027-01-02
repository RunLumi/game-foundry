extends "res://tests/monkey.gd"


func run() -> void:
    await monkey(Vector2i(320, 568), 403)
    finish("monkey phone small")
