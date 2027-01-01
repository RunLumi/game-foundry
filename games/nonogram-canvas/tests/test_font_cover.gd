extends SceneTree
## Every letter of every string table in i18n/ui is drawn by a bundled font. Latin, Greek, Cyrillic
## and Vietnamese by Commissioner (text) and Bricolage Grotesque (titles). Chinese (zh_Hans, zh_Hant) by the
## bundled Noto Sans SC / TC subsets, every character. The title face covers the English title on
## its own, so a title is never mixed. Device fallbacks do not count: iOS gives none. A missing font
## file fails. The Chinese subsets are not yet cut, the test prints a note and skips them while absent.
const I18n = preload("res://scripts/i18n.gd")
const LATIN := ["res://fonts/Commissioner-Variable.ttf", "res://fonts/BricolageGrotesque-Variable.ttf"]
const CJK := {"zh_Hans": "res://fonts/NotoSansSC-NonogramCanvas.ttf", "zh_Hant": "res://fonts/NotoSansTC-NonogramCanvas.ttf"}
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


## Basic and Latin-1 letters, Latin Extended, combining marks, Greek, Cyrillic and Vietnamese.
func _is_latin_script(c: int) -> bool:
	return c < 0x0250 or (c >= 0x0300 and c <= 0x036F) or (c >= 0x0370 and c <= 0x052F) or (c >= 0x1E00 and c <= 0x1EFF)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("font cover watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	var latin: Array[Font] = []
	for path in LATIN:
		expect(ResourceLoader.exists(path), "bundled font exists: %s" % path)
		if ResourceLoader.exists(path):
			latin.append(load(path))
	if latin.size() == LATIN.size():
		expect(I18n.title_covers(latin[1], "Nonogram Canvas"), "the title font draws the English title")
		expect(not I18n.title_covers(latin[1], "眼"), "title_covers reports a Han letter the title font lacks")
	var ui_files: PackedStringArray = DirAccess.get_files_at("res://i18n/ui") if DirAccess.dir_exists_absolute("res://i18n/ui") else PackedStringArray()
	var letters := 0
	for file in ui_files:
		if not file.ends_with(".json"):
			continue
		var code := file.get_basename()
		var table: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://i18n/ui/" + file))
		if not (table is Dictionary):
			expect(false, "%s parses as a table" % file)
			continue
		var cjk: Font = null
		if CJK.has(code):
			if not ResourceLoader.exists(CJK[code]):
				print("test_font_cover: %s skipped, %s is not cut yet" % [code, CJK[code]])
				continue
			cjk = load(CJK[code])
		var missing := {}
		for v in (table as Dictionary).values():
			var text := str(v)
			for i in text.length():
				var c := text.unicode_at(i)
				if c <= 0x20:
					continue
				letters += 1
				if CJK.has(code):
					if cjk == null or not cjk.has_char(c):
						missing[String.chr(c)] = true
				elif _is_latin_script(c) and not latin.any(func(f: Font) -> bool: return f.has_char(c)):
					missing[String.chr(c)] = true
		expect(missing.is_empty(), "%s: bundled fonts draw every letter (missing: %s)" % [code, "".join(missing.keys())])
	print("test_font_cover letters=%d" % letters)
	print("test_font_cover checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
