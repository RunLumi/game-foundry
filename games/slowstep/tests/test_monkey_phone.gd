extends "res://tests/monkey.gd"


func run() -> void:
    await monkey(Vector2i(414, 896), 404)
    finish("monkey phone")
