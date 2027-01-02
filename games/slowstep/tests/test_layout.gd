extends "res://tests/base.gd"
## The page of the walk on every size, text size and contrast; the other pages keep to the width.

const Look = preload("res://scripts/look.gd")
const SIZES: Array = [
    Vector2i(320, 568), Vector2i(375, 667), Vector2i(414, 896), Vector2i(768, 1024), Vector2i(1024, 1366),
    Vector2i(568, 320), Vector2i(896, 414), Vector2i(1366, 1024),
]
const SLACK: float = 0.5

var seen: Dictionary = {}


## One report for each kind of fault, with the first place it showed and how often.
func fault(ok: bool, what: String, where: String) -> void:
    checks += 1
    if not ok:
        if not seen.has(what):
            seen[what] = [where, 0]
        seen[what][1] += 1


func run() -> void:
    wipe()
    var data: Dictionary = Progress.fresh()
    for n in range(1, 4):
        data["walk_number"] = n
        data = Gallery.finish(data, Gallery.replay(even_record(n, 20)))
    for size in SIZES:
        for scale in [1.0, 1.25, 1.5]:
            for contrast in [false, true]:
                await _one(size, scale, contrast, data)
    for what in seen:
        expect(false, "%s (first: %s; %d times)" % [what, seen[what][0], seen[what][1]])
    finish("layout")


func _one(size: Vector2i, scale: float, contrast: bool, data: Dictionary) -> void:
    var where: String = "%dx%d at %d%%%s" % [size.x, size.y, int(scale * 100), " high contrast" if contrast else ""]
    wipe()
    var start: Dictionary = data.duplicate(true)
    start["walk_number"] = 4
    start["current"] = Gallery.blank_record(4, "normal", "short")
    Progress.save(start)
    var app: Control = await make_app(size, {"text_scale": scale, "high_contrast": contrast})
    var stone: Rect2 = app.step_button.get_global_rect()
    _walk_page(app, size, where + ", first start")
    for i in range(20):
        step(app, 1.8 if i != 7 else 0.4)
        await process_frame
        _walk_page(app, size, "%s, step %d" % [where, i + 1])
        fault(app.step_button.get_global_rect() == stone, "the Step button moves", "%s, step %d" % [where, i + 1])
        if i == 9:
            # The longest lines: each reason and each prompt.
            for reason in ["fast", "uneven", "late"]:
                app.why = reason
                app._refresh()
                await process_frame
                _walk_page(app, size, where + ", " + reason)
            app.why = ""
            var kept: Dictionary = app.state["prompt"]
            for index in range(Rules.PROMPT_COUNT):
                app.state["prompt"] = {"index": index, "until": 1.0e12}
                app._refresh()
                await process_frame
                _walk_page(app, size, "%s, prompt %d" % [where, index])
                fault(app.step_button.get_global_rect() == stone, "the Step button moves for a prompt", where)
            app.state["prompt"] = kept
            app._refresh()
    advance(app, 2.0)
    await frames(3)
    _walk_page(app, size, where + ", finished")
    fault(app.step_button.get_global_rect() == stone, "the Step button moves at the end", where)
    for page in ["help", "menu", "language", "gallery", "painting"]:
        app._open(page if page != "painting" else "gallery")
        if page == "painting":
            app.pages.painting = 1
            app.pages.open(page)
        await frames(3)
        _page(app, size, where + ", " + page)
        app.pages.close()
        await process_frame
    await free_app(app)
    wipe()
    write_file(Progress.FILE_PATH, "{")
    app = await make_app(size, {}, true)
    app.data["settings"]["text_scale"] = scale
    app.data["settings"]["high_contrast"] = contrast
    app.data["settings"]["lang"] = "en"
    app.dress()
    await frames(3)
    _walk_page(app, size, where + ", damaged save")
    await free_app(app)


func _walk_page(app: Control, size: Vector2i, where: String) -> void:
    var screen := Rect2(Vector2.ZERO, Vector2(size)).grow(SLACK)
    var shown: Array = []
    for control in controls(app.stage):
        if control is ScrollContainer or control is ScrollBar:
            fault(false, "the page of the walk scrolls", where)
        var parent: Node = control.get_parent()
        if parent == app.stage or parent == app.head or parent == app.chips:
            if control != app.head and control != app.chips:
                shown.append(control)
    for control in shown:
        var rect: Rect2 = control.get_global_rect()
        var name_: String = _name(app, control)
        fault(screen.encloses(rect), name_ + " leaves the screen", "%s %s" % [where, str(rect)])
        if control is BaseButton:
            fault(rect.size.x >= 44.0 - SLACK and rect.size.y >= 44.0 - SLACK, name_ + " is under 44 px", "%s %s" % [where, str(rect.size)])
        if control is Label or (control is Button and control.text != ""):
            fault(control.get_theme_font_size("font_size") >= 16, name_ + " has letters under 16 px", where)
        if control is Label and control.text != "":
            if control.autowrap_mode == TextServer.AUTOWRAP_OFF:
                var wide: float = control.get_theme_font("font").get_string_size(control.text, HORIZONTAL_ALIGNMENT_LEFT, -1, control.get_theme_font_size("font_size")).x
                fault(wide <= rect.size.x + 1.0, name_ + " is cut off", "%s '%s' %.0f > %.0f" % [where, control.text, wide, rect.size.x])
            else:
                fault(control.get_visible_line_count() >= control.get_line_count(), name_ + " loses lines", where)
        if control is Button and control.text != "" and control.get_parent() == app.chips:
            var room: float = rect.size.x - 20.0
            var wide: float = control.get_theme_font("font").get_string_size(control.text, HORIZONTAL_ALIGNMENT_LEFT, -1, control.get_theme_font_size("font_size")).x
            fault(wide <= room, name_ + " is cut off", "%s '%s' %.0f > %.0f" % [where, control.text, wide, room])
    for i in range(shown.size()):
        for j in range(i + 1, shown.size()):
            var overlap: Rect2 = shown[i].get_global_rect().grow(-SLACK).intersection(shown[j].get_global_rect().grow(-SLACK))
            fault(not overlap.has_area(), "%s overlaps %s" % [_name(app, shown[i]), _name(app, shown[j])], "%s %s" % [where, str(overlap)])
    var caption: Label = app.step_button.caption
    fault(caption.get_theme_font_size("font_size") >= 16, "the Step caption is under 16 px", where)
    fault(app.step_button.get_global_rect().grow(SLACK).encloses(caption.get_global_rect()), "the Step caption leaves the button",
        "%s %s in %s" % [where, str(caption.get_global_rect()), str(app.step_button.get_global_rect())])
    if size.y > size.x:
        fault(app.sheet.size.y >= 0.3 * size.y, "the sheet has under 30 % of the height", "%s %.0f" % [where, app.sheet.size.y])


func _name(app: Control, control: Control) -> String:
    for key in ["title", "undo_button", "gallery_button", "help_button", "menu_button", "sheet", "plate_name", "plate_count", "step_button", "status"]:
        if app.get(key) == control:
            return key
    return "a length button"


func _page(app: Control, size: Vector2i, where: String) -> void:
    var page: String = app.pages.current
    for control in controls(app.pages):
        var rect: Rect2 = control.get_global_rect()
        if control is Label or control is BaseButton:
            fault(rect.position.x >= -SLACK and rect.end.x <= size.x + SLACK, "%s: a %s leaves the width" % [page, control.get_class()],
                "%s %s '%s'" % [where, str(rect), str(control.get("text"))])
            if control is Label or control.get("text") != "":
                fault(control.get_theme_font_size("font_size") >= 16, page + ": letters under 16 px", where)
        if control is BaseButton:
            fault(rect.size.x >= 44.0 - SLACK and rect.size.y >= 44.0 - SLACK, page + ": a button under 44 px", "%s %s" % [where, str(rect.size)])
        if control is Button and control.text != "" and not control is CheckButton:
            # Words wrap, but one word wider than the button is cut.
            var size_: int = control.get_theme_font_size("font_size")
            var room: float = rect.size.x - control.get_theme_stylebox("normal").get_minimum_size().x
            for word in control.text.split(" ", false):
                var wide: float = control.get_theme_font("font").get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
                fault(wide <= room + 1.0, "%s: the word '%s' is cut" % [page, word], "%s %.0f > %.0f" % [where, wide, room])
    var close: Rect2 = app.pages.close_button.get_global_rect()
    fault(Rect2(Vector2.ZERO, Vector2(size)).grow(SLACK).encloses(close), page + ": Back is off the screen", "%s %s" % [where, str(close)])
