extends Button
## The one big control: a round stone with a brush circle round it. The circle closes at the first
## moment at which a step is clear and grows pale when that time is over (Rules.window). When there
## is nothing to measure from it is closed: step whenever you like.

const Look = preload("res://scripts/look.gd")
const Palette = preload("res://scripts/palette.gd")
const Route = preload("res://scripts/route.gd")
const BRISTLES: int = 5

enum Ring { NONE, OPEN, CLOSED, PALE }

var motion: bool = true
var guide: bool = true
var from: float = 0.0
var until: float = INF
var elapsed: float = 0.0
var caption: Label


func _init() -> void:
    flat = true
    for name in ["normal", "hover", "pressed", "disabled", "focus"]:
        add_theme_stylebox_override(name, StyleBoxEmpty.new())
    caption = Label.new()
    caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
    caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    caption.autowrap_mode = TextServer.AUTOWRAP_WORD
    add_child(caption)
    resized.connect(_fit)
    for what in [button_down, button_up, focus_entered, focus_exited]:
        (what as Signal).connect(queue_redraw)


## A phone sends a finger twice: as the mouse event Godot makes of it, and as the touch itself. A button
## that answers on the way down (Godot 4.7.2) takes both, and one tap would be two steps.
func _gui_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        accept_event()


func set_caption(text_: String) -> void:
    if caption.text != text_:
        caption.text = text_
        accessibility_name = text_
    _fit()


func radius() -> float:
    return minf(size.x, size.y) * 0.5 - 1.0


func stone() -> float:
    return radius() * 0.76


## The largest letters, 32 down to 16, whose words stand inside the stone.
func _fit() -> void:
    var side: float = stone() * 1.8
    var font: Font = Look.bold
    if font == null or side < 20.0:
        return
    caption.add_theme_font_override("font", font)
    caption.add_theme_color_override("font_color", Palette.CREAM)
    var font_size: int = Look.px(32)
    while font_size > 16:
        var words: float = 0.0
        for word in caption.text.split(" "):
            words = maxf(words, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
        var tall: float = font.get_multiline_string_size(caption.text, HORIZONTAL_ALIGNMENT_CENTER, side, font_size).y
        # The corners of the block must stay inside the round stone.
        if words <= side and Vector2(words, tall * 0.8).length() <= stone() * 1.96 and tall <= side * 0.82:
            break
        font_size -= 1
    caption.add_theme_font_size_override("font_size", font_size)
    caption.size = Vector2(side, stone() * 2.0)
    caption.position = (size - caption.size) * 0.5
    queue_redraw()


func ring() -> Ring:
    if not guide or disabled:
        return Ring.NONE
    if elapsed < from:
        return Ring.OPEN
    return Ring.CLOSED if elapsed <= until else Ring.PALE


func measure(window: Array, seconds: float) -> void:
    var before: Ring = ring()
    from = window[0]
    until = window[1]
    elapsed = seconds
    if ring() != before or (motion and ring() == Ring.OPEN):
        queue_redraw()


func _draw() -> void:
    var centre: Vector2 = size * 0.5
    var pressed_now: bool = button_pressed or is_pressed()
    var r: float = stone() * (0.96 if pressed_now else 1.0)
    draw_circle(centre + Vector2(0.0, 3.0), r, Palette.SHADOW, true, -1.0, true)
    draw_circle(centre, r, Palette.MOSS_PRESSED if pressed_now else Color(Look.moss(), 0.62 if disabled else 1.0), true, -1.0, true)
    if has_focus(true):
        draw_arc(centre, r - 5.0, 0.0, TAU, 64, Palette.CREAM, 3.0, true)
    match ring():
        Ring.OPEN:
            draw_arc(centre, radius() * 0.9, 0.0, TAU, 72, Color(Look.ink(), 0.28), 1.5, true)
            if motion:
                _brush(centre, clampf(elapsed / from, 0.0, 1.0), 1.0)
        Ring.CLOSED:
            _brush(centre, 1.0, 1.0)
        Ring.PALE:
            _brush(centre, 1.0, 0.34)


## One stroke of a wide dry brush, from the top round to the right.
func _brush(centre: Vector2, share: float, strength: float) -> void:
    if share <= 0.01:
        return
    draw_ring(self, centre, radius() * 0.9, share, Color(Look.ink(), strength), radius() * 0.13)


static func draw_ring(on: CanvasItem, centre: Vector2, r: float, share: float, colour: Color, width: float) -> void:
    var parts: int = maxi(3, int(72.0 * share))
    for b in range(BRISTLES):
        var out := PackedVector2Array()
        var inks := PackedColorArray()
        var lane: float = (float(b) / (BRISTLES - 1) - 0.5) * width
        for i in range(parts + 1):
            var along: float = share * i / parts
            var thin: float = 1.0 - 0.55 * along
            out.append(centre + Vector2.from_angle(-PI * 0.5 + TAU * along) * (r + lane * thin))
            var dry: float = 1.0 - smoothstep(0.45, 1.0, along) * 0.75 * Route.unit(i / 3, b + 7)
            inks.append(Color(colour, colour.a * dry))
        on.draw_polyline_colors(out, inks, width / BRISTLES * 1.5, true)
