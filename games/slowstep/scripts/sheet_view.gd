extends Control
## The sheet of paper with a walk on it. Draws only: main.gd and pages.gd hand it a walk. Each step
## uncovers its part of the picture (route.gd); blots and the seal lie on top.

const Look = preload("res://scripts/look.gd")
const Palette = preload("res://scripts/palette.gd")
const Painting = preload("res://scripts/painting.gd")
const Route = preload("res://scripts/route.gd")
const Rules = preload("res://scripts/slowstep_rules.gd")
const INK_SHADER = preload("res://shaders/ink.gdshader")
const GRAIN = preload("res://art/grain.png")

const BLOOM_SECONDS: float = 0.9
const SEAL_SECONDS: float = 0.3
const SEAL_TILT: float = -0.07
const SEAL_FROM: float = 1.35
const INK_OF: Dictionary = {"clean": 255, "loose": 128, "smudge": 0}

var small: bool = false
var motion: bool = true
var walk: Dictionary = {}
var number: int = 0
## 0.0 to 1.0: how far the newest ink has spread, how far the seal has settled. Both rest at 1.0.
var bloom: float = 1.0
var seal: float = 1.0
var _paint: ColorRect
var _marks: Control
var _mask: ImageTexture = null
var _picture: int = -1


func _init() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    _paint = ColorRect.new()
    _paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _paint.set_anchors_preset(Control.PRESET_FULL_RECT)
    var material_ := ShaderMaterial.new()
    material_.shader = INK_SHADER
    material_.set_shader_parameter("grain", GRAIN)
    _paint.material = material_
    add_child(_paint)
    _marks = Control.new()
    _marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _marks.set_anchors_preset(Control.PRESET_FULL_RECT)
    _marks.clip_contents = true
    _marks.draw.connect(_draw_marks)
    add_child(_marks)
    resized.connect(refresh)


func margin() -> float:
    return 5.0 if small else 13.0


## Shows a walk. `fresh` is true right after a step: its ink spreads, and the last one is sealed.
func show_walk(state: Dictionary, walk_number: int, fresh: bool = false) -> void:
    walk = state
    number = walk_number
    bloom = 0.0 if fresh and motion else 1.0
    seal = 0.0 if fresh and motion and Rules.is_done(state) else 1.0
    var picture: int = Painting.index_for(int(state["seed"]))
    if picture != _picture:
        _picture = picture
        _shade("art", load(Painting.file(picture, small)))
    _fill_mask()
    refresh()


func refresh() -> void:
    _shade("sheet", size)
    _shade("margin", margin())
    _shade("paper", Look.sheet())
    _shade("contrast", 1.3 if Look.high_contrast else 1.0)
    _shade("bloom", bloom)
    queue_redraw()
    _marks.queue_redraw()


func _process(delta: float) -> void:
    if bloom >= 1.0 and seal >= 1.0:
        return
    bloom = minf(1.0, bloom + delta / BLOOM_SECONDS)
    if bloom > 0.45:
        seal = minf(1.0, seal + delta / SEAL_SECONDS)
    _shade("bloom", bloom)
    _marks.queue_redraw()


func _shade(key: String, value: Variant) -> void:
    (_paint.material as ShaderMaterial).set_shader_parameter(key, value)


## Bytes of the mask: see shaders/ink.gdshader.
func mask_bytes() -> PackedByteArray:
    var outcomes: Array = walk["outcomes"]
    var target: int = int(walk["target"])
    var kind: int = Route.kind_for(int(walk["seed"]))
    var cells: PackedInt32Array = Route.map(target, kind)
    var done: int = outcomes.size()
    var centre: Vector2 = Route.places(target, kind)[done - 1] if done > 0 else Vector2.ZERO
    var reach: float = 1.5 / sqrt(float(target))
    var out := PackedByteArray()
    out.resize(cells.size() * 4)
    for i in range(cells.size()):
        var step: int = cells[i]
        if step >= done:
            out[i * 4 + 1] = 255
            out[i * 4 + 3] = 255
            continue
        out[i * 4] = 255
        out[i * 4 + 1] = int(INK_OF[outcomes[step]])
        if step == done - 1:
            var p := Vector2((i % Route.CELLS + 0.5) / Route.CELLS, (i / Route.CELLS + 0.5) / Route.CELLS)
            out[i * 4 + 2] = int(clampf(p.distance_to(centre) / reach, 0.0, 1.0) * 255.0)
        else:
            out[i * 4 + 3] = 255
    return out


func _fill_mask() -> void:
    var image := Image.create_from_data(Route.CELLS, Route.CELLS, false, Image.FORMAT_RGBA8, mask_bytes())
    if _mask == null:
        _mask = ImageTexture.create_from_image(image)
        _shade("mask", _mask)
    else:
        _mask.update(image)


func _draw() -> void:
    var shadow := StyleBoxFlat.new()
    shadow.bg_color = Palette.SHADOW
    shadow.shadow_color = Palette.SHADOW
    shadow.shadow_size = 3 if small else 9
    shadow.shadow_offset = Vector2(0.0, 2.0 if small else 5.0)
    draw_style_box(shadow, Rect2(Vector2.ONE * 3.0, size - Vector2.ONE * 6.0))


## Steps at which something ran: blots of the walk and, in old walks, the times the app was left.
func blot_steps() -> Array:
    var out: Array = []
    for k in range((walk["outcomes"] as Array).size()):
        if walk["outcomes"][k] == "smudge":
            out.append(k)
    for k in walk["extra_blots"]:
        out.append(mini(int(k), int(walk["target"]) - 1))
    return out


func _draw_marks() -> void:
    if walk.is_empty():
        return
    var spots: PackedVector2Array = Route.places(int(walk["target"]), Route.kind_for(int(walk["seed"])))
    var newest: int = (walk["outcomes"] as Array).size() - 1
    for k in blot_steps():
        var grown: float = (1.0 - pow(1.0 - bloom, 3.0)) if k == newest else 1.0
        draw_blot(_marks, _place(spots[k]), minf(size.x, size.y) * 0.05 * grown, k)
    if Rules.is_done(walk):
        _draw_seal()


func _place(spot: Vector2) -> Vector2:
    return Vector2.ONE * margin() + spot * (size - Vector2.ONE * 2.0 * margin())


## A drop of ink that ran: a round ragged body, a dark heart and splashes. Also used
## by the help page.
static func draw_blot(on: CanvasItem, at: Vector2, radius: float, salt: int) -> void:
    if radius < 0.5:
        return
    for layer in [[1.0, 0.66, 0], [0.66, 0.5, 11]]:
        on.draw_colored_polygon(_drop(at, radius * layer[0], salt + layer[2]), Color(Palette.BLOT, layer[1]))
    var rim: PackedVector2Array = _drop(at, radius, salt)
    rim.append(rim[0])
    on.draw_polyline(rim, Color(Palette.BLOT, 0.75), maxf(0.8, radius * 0.06), true)
    for i in range(5):
        var away := Vector2.from_angle(TAU * (i + Route.unit(i, salt + 50)) / 5.0) * radius * (1.35 + 0.75 * Route.unit(i, salt + 60))
        on.draw_circle(at + away, radius * (0.05 + 0.11 * Route.unit(i, salt + 70)), Color(Palette.BLOT, 0.8), true, -1.0, true)


## A round outline bent by a few slow waves and some fine ones.
static func _drop(at: Vector2, radius: float, salt: int) -> PackedVector2Array:
    var out := PackedVector2Array()
    for i in range(72):
        var turn: float = TAU * i / 72.0
        var r: float = 0.9
        for wave in [2, 3, 5, 9, 14]:
            r += 0.17 / sqrt(float(wave)) * sin(turn * wave + TAU * Route.unit(wave, salt + 90))
        out.append(at + Vector2.from_angle(turn) * radius * r)
    return out


## The red seal with the number of the walk, pressed into the lower right corner.
func seal_scale() -> float:
    if seal >= 1.0:
        return 1.0
    return lerpf(SEAL_FROM, 1.0, 1.0 - pow(1.0 - clampf(seal, 0.0, 1.0), 2.0))


func _draw_seal() -> void:
    if seal <= 0.0:
        return
    var label: String = str(number)
    var side: float = maxf(20.0, minf(size.x, size.y) * (0.16 if small else 0.125))
    var font_size: int = int(side * (0.56 if label.length() < 3 else 0.42))
    var wide: float = Look.title.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
    var box := Vector2(maxf(side, wide + side * 0.4), side)
    var at: Vector2 = size - Vector2.ONE * (margin() + side * 0.35) - box * 0.5
    _marks.draw_set_transform(at, SEAL_TILT, Vector2.ONE * seal_scale())
    var stamp := StyleBoxFlat.new()
    stamp.bg_color = Palette.VERMILION
    stamp.set_corner_radius_all(int(side * 0.16))
    _marks.draw_style_box(stamp, Rect2(-box * 0.5, box))
    var rim := StyleBoxFlat.new()
    rim.draw_center = false
    rim.border_color = Palette.SHEET
    rim.set_border_width_all(maxi(1, int(side * 0.035)))
    rim.set_corner_radius_all(int(side * 0.1))
    _marks.draw_style_box(rim, Rect2(-box * 0.5, box).grow(-side * 0.075))
    var drop: float = (Look.title.get_ascent(font_size) - Look.title.get_descent(font_size)) * 0.5
    _marks.draw_string(Look.title, Vector2(-wide * 0.5, drop), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Palette.SHEET)
    _marks.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
