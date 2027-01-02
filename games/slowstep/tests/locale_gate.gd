extends RefCounted
## The language gate, run by test_locales_a.gd to _d.gd, each with a quarter of the languages. In every
## language, at two phone sizes, with normal and largest text: all texts are translated, stand on the
## screen and inside their boxes, no letter is missing, buttons can be hit, Step stays in place.

const I18n = preload("res://scripts/i18n.gd")
const Look = preload("res://scripts/look.gd")
const Rules = preload("res://scripts/slowstep_rules.gd")
const Words = preload("res://scripts/words.gd")
const SIZES: Array = [Vector2i(375, 667), Vector2i(414, 896)]
## Names and signs that are the same everywhere.
const SAME: Array = ["Slowstep", "100%", "125%", "150%"]

var tree: SceneTree
var checks: int = 0
var failures: int = 0
var foreign: Dictionary = {}
var drawn: Dictionary = {}


func expect(ok: bool, what: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        if failures <= 60:
            push_error("FAIL: " + what)


func run(tree_: SceneTree, part: int, parts: int) -> void:
    tree = tree_
    for path in ["user://slowstep_save.json", "user://foundry_review_gate.json"]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
    var english: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/en.json"))
    var offered: Array = I18n.offered()
    expect(offered.size() == 75, "75 languages are offered, not %d" % offered.size())
    expect(not offered.any(func(p: Array) -> bool: return p[0] == "vi"), "no Vietnamese")
    for i in range(offered.size()):
        if i % parts != part:
            continue
        var lang: String = offered[i][0]
        var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/%s.json" % lang))
        foreign = {}
        for key in english:
            expect(str(table.get(key, "")) != "", "%s has \"%s\"" % [lang, key])
            if lang != "en" and table.get(key, "") != english[key]:
                foreign[english[key]] = true
        for size in SIZES:
            for scale in [1.0, 1.5]:
                await _walk_through(lang, size, scale)
    print("Slowstep languages %d: %d checks, %d failures" % [part + 1, checks, failures])
    await tree.create_timer(0.5).timeout   # the audio server lets go of the last note, or it counts as leaked
    tree.quit(1 if failures > 0 else 0)


func _walk_through(lang: String, size: Vector2i, scale: float) -> void:
    var vp := SubViewport.new()
    vp.size = size
    tree.root.add_child(vp)
    var app: Control = load("res://scenes/main.tscn").instantiate()
    vp.add_child(app)
    app.data = app.Progress.fresh()
    app.data["settings"]["text_scale"] = scale
    app.data["settings"]["lang"] = lang
    app._take_walk()
    app.dress()
    await tree.process_frame
    var tag: String = "%s %dx%d %d%%" % [lang, size.x, size.y, int(scale * 100.0)]
    if TranslationServer.get_locale() != lang:
        # A bare machine without a font for the script shows English by design; macOS has them all.
        expect(OS.get_name() != "macOS", tag + ": this Mac draws the language")
        vp.queue_free()
        await tree.process_frame
        return
    _look(app, size, tag + " start")
    var step_at: Rect2 = app.step_button.get_global_rect()
    app.data["settings"]["intro_seen"] = true
    app._refresh()
    _look(app, size, tag + " second walk")
    app._on_step_pressed()
    for why in ["fast", "uneven", "late", ""]:
        app.why = why
        app._refresh()
        _look(app, size, tag + " " + why)
    for i in range(Rules.PROMPT_COUNT):
        app.state["prompt"] = {"index": i, "until": INF}
        app._refresh()
        _status(app, tag + " prompt")
    if size.x == 375:
        for picture in range(24):
            app.state["seed"] = picture
            app._refresh()
            _fits(app.plate_name, tag + " picture")
    expect(step_at.is_equal_approx(app.step_button.get_global_rect()), tag + ": Step stays where it is")
    for i in range(19):
        app.state = Rules.add_step(app.state, float(app.state["last_event_t"]) + 2.0)["state"]
    app.data = app.Gallery.finish(app.data, app.state)
    app.step_button.disabled = false
    app._refresh()
    _look(app, size, tag + " sealed")
    for page in ["help", "menu", "gallery", "painting"]:
        app.pages.painting = int(app.data["walk_number"])
        app.stage.visible = false
        app.pages.open(page)
        for ask in app.pages.column.find_children("*", "VBoxContainer", true, false):
            (ask as Control).visible = true
        await tree.process_frame
        await tree.process_frame
        _look(app, size, tag + " " + page)
    vp.queue_free()
    await tree.process_frame


func _look(app: Control, size: Vector2i, tag: String) -> void:
    if app.stage.visible:
        _status(app, tag)
    for node in app.find_children("*", "Control", true, false):
        var c := node as Control
        if not c.is_visible_in_tree() or not (c is Label or c is Button):
            continue
        var text: String = c.atr(str(c.get("text")))
        var r: Rect2 = c.get_global_rect()
        if c is Button and not (c as Button).disabled:
            expect(r.size.x >= 43.5 and r.size.y >= 43.5, "%s: \"%s\" can be hit (%s)" % [tag, text.left(20), r.size])
        if text.strip_edges() == "":
            continue
        expect(r.position.x >= -0.5 and r.end.x <= size.x + 0.5, "%s: \"%s\" stays on the screen (%d to %d)" % [tag, text.left(30), r.position.x, r.end.x])
        expect(not foreign.has(text), "%s: \"%s\" is translated" % [tag, text.left(40)])
        _fits(c, tag)
        _letters(c, text, tag)


## The longest word and the whole text stand inside the box.
func _fits(c: Control, tag: String) -> void:
    var text: String = c.atr(str(c.get("text")))
    var font: Font = c.get_theme_font("font")
    var size: int = c.get_theme_font_size("font_size")
    expect(size >= 16, "%s: \"%s\" has letters of %d" % [tag, text.left(30), size])
    var room: float = c.size.x - (28.0 if c is Button and not c is CheckButton else 0.0)
    var wraps: bool = int(c.get("autowrap_mode")) != TextServer.AUTOWRAP_OFF
    var longest: float = 0.0
    for word in (text.split(" ") if wraps else PackedStringArray([text])):
        longest = maxf(longest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
    var breaks_anywhere: bool = wraps and not I18n.spaced()
    expect(breaks_anywhere or longest <= room + 1.0, "%s: \"%s\" is %d wide and has %d" % [tag, text.left(40), longest, room])


func _status(app: Control, tag: String) -> void:
    var s: Label = app.status
    if not s.is_visible_in_tree() or s.text == "":
        return
    var tall: float = s.get_line_count() * s.get_line_height()
    expect(tall <= s.size.y + 1.0 or s.global_position.y + tall <= app.size.y - 2.0, "%s: the status \"%s\" is %d tall and has %d" % [tag, s.text.left(40), tall, s.size.y])
    expect(not foreign.has(s.text), "%s: \"%s\" is translated" % [tag, s.text.left(40)])


func _letters(c: Control, text: String, tag: String) -> void:
    var font: Font = c.get_theme_font("font")
    for i in range(text.length()):
        var ch: int = text.unicode_at(i)
        var key: String = "%d:%d" % [font.get_instance_id(), ch]
        if ch <= 0x20 or (ch >= 0x200B and ch <= 0x200F) or drawn.has(key):
            continue
        var ok: bool = font.has_char(ch) or font.fallbacks.any(func(f: Font) -> bool: return f.has_char(ch))
        if ok:
            drawn[key] = true
        elif OS.get_name() == "macOS" or TranslationServer.get_locale().begins_with("zh"):
            expect(false, "%s: a font draws U+%04X" % [tag, ch])
