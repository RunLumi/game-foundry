extends "res://tests/base.gd"
## The sheet of paper: what the mask says, how the ink settles, and that it is always the same.

const SheetView = preload("res://scripts/sheet_view.gd")
const Look = preload("res://scripts/look.gd")
const Route = preload("res://scripts/route.gd")
const WANT: Dictionary = {"clean": 255, "loose": 128, "smudge": 0}


func view() -> Control:
    var out := SheetView.new()
    out.size = Vector2(380, 470)
    root.add_child(out)
    return out


func run() -> void:
    Look.load_fonts()   # the seal is drawn with the title font
    var sheet: Control = view()
    _bytes(sheet)
    _finished(sheet)
    await _settles(sheet)
    sheet.queue_free()
    await frames(2)
    finish("sheet")


func _bytes(sheet: Control) -> void:
    var state: Dictionary = Rules.new_walk(Rules.seed_for_walk(2), "normal", 20)
    sheet.show_walk(state, 2)
    var before: PackedByteArray = sheet.mask_bytes()
    var t: float = 1.0
    # clear, clear, hurried, clear, late, clear ... 20 steps
    var gaps: Array = [0.0, 1.8, 0.5, 4.0, 1.8, 1.8]
    for i in range(20):
        t += gaps[i % gaps.size()] if i > 0 else 0.0
        state = Rules.add_step(state, t + i * 0.001)["state"]
        sheet.show_walk(state, 2)
        var bytes: PackedByteArray = sheet.mask_bytes()
        expect(bytes != before, "step %d changes the sheet" % (i + 1))
        before = bytes
        var cells: PackedInt32Array = Route.map(20, Route.kind_for(int(state["seed"])))
        var wrong: int = 0
        for c in range(cells.size()):
            var k: int = cells[c]
            if k > i:
                if bytes[c * 4] != 0 or bytes[c * 4 + 1] != 255 or bytes[c * 4 + 3] != 255:
                    wrong += 1
            elif bytes[c * 4] != 255 or bytes[c * 4 + 1] != WANT[state["outcomes"][k]] or bytes[c * 4 + 3] != (0 if k == i else 255):
                wrong += 1
        expect(wrong == 0, "step %d: %d cells with wrong bytes" % [i + 1, wrong])
    for outcome in WANT:
        expect((state["outcomes"] as Array).has(outcome), "the walk had a %s step" % outcome)
    var again: Control = view()
    again.show_walk(Rules.replay(int(state["seed"]), "normal", 20, state["events"]), 2)
    expect(again.mask_bytes() == before, "the same walk gives the same bytes")
    again.queue_free()


func _finished(sheet: Control) -> void:
    for target in [20, 40, 80]:
        for n in [1, 2, 3, 4, 5, 6, 7, 8]:
            var walk: Dictionary = Gallery.replay(even_record(n, target))
            sheet.show_walk(walk, n)
            var bytes: PackedByteArray = sheet.mask_bytes()
            var blank: int = 0
            for c in range(bytes.size() / 4):
                if bytes[c * 4] != 255:
                    blank += 1
            expect(Rules.is_done(walk) and blank == 0, "walk %d of %d: %d cells left blank" % [n, target, blank])


func _settles(sheet: Control) -> void:
    var done: Dictionary = Gallery.replay(even_record(1, 20))
    sheet.motion = true
    sheet.show_walk(done, 1, true)
    expect(sheet.bloom == 0.0 and sheet.seal == 0.0, "fresh ink starts to spread")
    var deadline: int = Time.get_ticks_msec() + 5000
    while (sheet.bloom < 1.0 or sheet.seal < 1.0) and Time.get_ticks_msec() < deadline:
        await process_frame
    await frames(5)
    expect(sheet.bloom == 1.0 and sheet.seal == 1.0 and sheet.seal_scale() == 1.0, "bloom and seal rest at exactly 1")
    sheet.show_walk(done, 1)
    expect(sheet.bloom == 1.0 and sheet.seal == 1.0, "an old walk is shown dry")
    sheet.motion = false
    sheet.show_walk(done, 1, true)
    expect(sheet.bloom == 1.0 and sheet.seal == 1.0 and sheet.seal_scale() == 1.0, "motion off: instant")
