extends Button
## A round button with a drawn sign: "undo", "gallery", "help", "menu", "close", "back".

const Look = preload("res://scripts/look.gd")

var sign_: String = ""


func _init(kind: String = "", spoken: String = "") -> void:
    sign_ = kind
    accessibility_name = spoken
    tooltip_text = spoken
    custom_minimum_size = Vector2(48.0, 48.0)
    for name in ["normal", "hover", "pressed", "disabled"]:
        add_theme_stylebox_override(name, StyleBoxEmpty.new())
    for what in [button_down, button_up, mouse_entered, mouse_exited]:
        (what as Signal).connect(queue_redraw)


func _draw() -> void:
    var c: Vector2 = size * 0.5
    var ink := Color(Look.ink(), 0.35 if disabled else 1.0)
    if is_pressed():
        draw_circle(c, 22.0, Color(Look.edge(), 0.35), true, -1.0, true)
    draw_sign(self, sign_, c, 11.0, ink)


static func draw_sign(on: CanvasItem, kind: String, c: Vector2, r: float, ink: Color) -> void:
    var w: float = r * 0.24
    match kind:
        "menu":
            for y in [-0.65, 0.0, 0.65]:
                on.draw_line(c + Vector2(-r, y * r), c + Vector2(r, y * r), ink, w, true)
        "close":
            on.draw_line(c + Vector2(-r, -r) * 0.72, c + Vector2(r, r) * 0.72, ink, w, true)
            on.draw_line(c + Vector2(r, -r) * 0.72, c + Vector2(-r, r) * 0.72, ink, w, true)
        "undo":
            on.draw_arc(c + Vector2(0.0, r * 0.12), r * 0.82, -PI * 0.82, PI * 0.55, 30, ink, w, true)
            var tip: Vector2 = c + Vector2(0.0, r * 0.12) + Vector2.from_angle(-PI * 0.82) * r * 0.82
            on.draw_colored_polygon(PackedVector2Array([tip + Vector2(-0.5, 0.42) * r, tip + Vector2(-0.3, -0.62) * r, tip + Vector2(0.62, 0.06) * r]), ink)
        "gallery":
            on.draw_rect(Rect2(c - Vector2(r, r * 0.85), Vector2(r, r * 0.85) * 2.0), ink, false, w, true)
            on.draw_polyline(PackedVector2Array([c + Vector2(-0.8, 0.6) * r, c + Vector2(-0.25, -0.15) * r, c + Vector2(0.1, 0.3) * r, c + Vector2(0.35, 0.02) * r, c + Vector2(0.8, 0.6) * r]), ink, w * 0.9, true)
            on.draw_circle(c + Vector2(0.42, -0.4) * r, r * 0.17, ink, true, -1.0, true)
        "help":
            on.draw_circle(c, r * 1.12, ink, false, w * 0.85, true)
            var size_: int = int(r * 1.6)
            var wide: float = Look.bold.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
            on.draw_string(Look.bold, c + Vector2(-wide * 0.5, r * 0.56), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, size_, ink)
