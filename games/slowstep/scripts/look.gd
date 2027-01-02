extends RefCounted
## What everything on the page is made of: fonts, colours for the chosen contrast, the theme.
## Titles: Zen Antique (SIL OFL, its Latin letters). Everything else: Figtree (SIL OFL). Letters that
## Figtree lacks come from Fira Sans, the bundled Chinese fonts or the device (see i18n.gd).

const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")

static var high_contrast: bool = false
static var scale: float = 1.0
static var title: FontVariation = null
static var text: FontVariation = null
static var bold: FontVariation = null


## Builds the fonts for the current language. False: this device has no letters for it.
static func load_fonts(with_names: bool = false) -> bool:
    if text == null:
        title = _face("res://fonts/ZenAntique-Latin.ttf", 0)
        text = _face("res://fonts/Figtree-Variable.ttf", 450)
        bold = _face("res://fonts/Figtree-Variable.ttf", 700)
    return I18n.attach_fallbacks([text, bold, title], with_names)


static func _face(path: String, weight: int) -> FontVariation:
    var face := FontVariation.new()
    face.base_font = load(path)
    var server := TextServerManager.get_primary_interface()
    if weight > 0:
        face.variation_opentype = {server.name_to_tag("wght"): weight}
        face.opentype_features = {server.name_to_tag("tnum"): 1}
    return face


static func px(base: int) -> int:
    return roundi(base * scale)


static func table() -> Color:
    return Palette.HC_TABLE if high_contrast else Palette.TABLE


static func sheet() -> Color:
    return Palette.HC_SHEET if high_contrast else Palette.SHEET


static func ink() -> Color:
    return Palette.HC_INK if high_contrast else Palette.INK


static func soft() -> Color:
    return Palette.HC_INK if high_contrast else Palette.INK_SOFT


static func moss() -> Color:
    return Palette.HC_MOSS if high_contrast else Palette.MOSS


static func edge() -> Color:
    return Palette.HC_EDGE if high_contrast else Palette.CHIP_EDGE


static func theme() -> Theme:
    var out := Theme.new()
    out.default_font = text
    out.default_font_size = px(20)
    out.set_color("font_color", "Label", ink())
    for kind in ["Button", "CheckButton"]:
        out.set_font("font", kind, bold)
        out.set_font_size("font_size", kind, px(20))
        for name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
            out.set_color(name, kind, ink())
        out.set_color("font_disabled_color", kind, soft())
        out.set_stylebox("focus", kind, _box(Color.TRANSPARENT, ink(), 3))
    var chip: Color = Palette.CREAM if high_contrast else Palette.CHIP
    out.set_stylebox("normal", "Button", _box(chip, edge(), 2))
    out.set_stylebox("hover", "Button", _box(Palette.CREAM, edge(), 2))
    out.set_stylebox("pressed", "Button", _box(Palette.CREAM, ink(), 4))
    out.set_stylebox("disabled", "Button", _box(Color(chip, 0.4), Color(edge(), 0.5), 1))
    for name in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
        out.set_stylebox(name, "CheckButton", _plain())
    out.set_icon("checked", "CheckButton", _switch(true, false))
    out.set_icon("unchecked", "CheckButton", _switch(false, false))
    out.set_icon("checked_mirrored", "CheckButton", _switch(true, true))
    out.set_icon("unchecked_mirrored", "CheckButton", _switch(false, true))
    out.set_constant("h_separation", "CheckButton", 12)
    out.set_stylebox("scroll", "VScrollBar", _bar(Color(edge(), 0.25)))
    for name in ["grabber", "grabber_highlight", "grabber_pressed"]:
        out.set_stylebox(name, "VScrollBar", _bar(edge()))
    return out


static func _box(fill: Color, line: Color, width: int) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = fill
    box.draw_center = fill.a > 0.0
    box.border_color = line
    box.set_border_width_all(width)
    box.set_corner_radius_all(14)
    box.content_margin_left = 14.0
    box.content_margin_right = 14.0
    box.content_margin_top = 9.0
    box.content_margin_bottom = 9.0
    return box


static func _plain() -> StyleBoxEmpty:
    var box := StyleBoxEmpty.new()
    box.content_margin_top = 10.0
    box.content_margin_bottom = 10.0
    box.content_margin_left = 2.0
    box.content_margin_right = 2.0
    return box


static func _bar(colour: Color) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = colour
    box.set_corner_radius_all(3)
    box.content_margin_left = 3.0
    box.content_margin_right = 3.0
    return box


## A switch: a filled track with the knob at the far end when on, an open track when off.
static func _switch(on: bool, mirrored: bool) -> ImageTexture:
    var w: int = 52
    var h: int = 30
    var image := Image.create(w, h, false, Image.FORMAT_RGBA8)
    var r: float = h * 0.5 - 1.0
    var knob_right: bool = on != mirrored
    var knob := Vector2(w - h * 0.5 if knob_right else h * 0.5, h * 0.5)
    for y in range(h):
        for x in range(w):
            var p := Vector2(x + 0.5, y + 0.5)
            var nearest := Vector2(clampf(p.x, h * 0.5, w - h * 0.5), h * 0.5)
            var d: float = p.distance_to(nearest) - r
            var inside: float = clampf(0.5 - d, 0.0, 1.0)
            var line: float = clampf(d + 3.0, 0.0, 1.0)
            var fill: Color = moss() if on else Color(table(), 1.0)
            var colour: Color = fill.lerp(moss() if on else ink(), line)
            var k: float = clampf(0.5 - (p.distance_to(knob) - (r - 5.0)), 0.0, 1.0)
            colour = colour.lerp(Palette.CREAM if on else ink(), k)
            image.set_pixel(x, y, Color(colour, inside))
    return ImageTexture.create_from_image(image)


## Makes a one-line label as small as needed, never under 16, so that it fits `width`.
static func fit(label: Label, base: int, width: float) -> void:
    var font: Font = label.get_theme_font("font")
    var size: int = px(base)
    while size > 16 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
        size -= 1
    label.add_theme_font_size_override("font_size", size)
