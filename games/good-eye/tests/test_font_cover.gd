extends SceneTree
## Every letter of every string table in i18n/ui is drawn by a bundled font. Chinese (zh_Hans,
## zh_Hant) by the bundled Noto Sans SC / TC subsets, every character. Latin, Greek, Cyrillic and
## Vietnamese by Bricolage Grotesque (titles) or Commissioner (everything else) together. Device
## fallbacks do not count: iOS gives none. A missing font file fails; the Chinese subsets are cut by
## tools/make_cjk_fonts.py. With no i18n/ui tables yet, the test passes with zero letters checked.
const I18n = preload("res://scripts/i18n.gd")
const LATIN := ["res://fonts/BricolageGrotesque-Variable.ttf", "res://fonts/Commissioner-Variable.ttf"]
const CJK := {"zh_Hans": "res://fonts/NotoSansSC-GoodEye.ttf", "zh_Hant": "res://fonts/NotoSansTC-GoodEye.ttf"}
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
	var latin: Array[Font] = []
	for path in LATIN:
		expect(ResourceLoader.exists(path), "bundled font exists: %s" % path)
		if ResourceLoader.exists(path):
			latin.append(load(path))
	# The title font covers the English master's title on its own, so a title is never mixed.
	if latin.size() == LATIN.size():
		expect(I18n.title_covers(latin[0], "Good Eye"), "the title font draws the English title")
		expect(not I18n.title_covers(latin[0], "眼"), "title_covers reports a Han letter the title font lacks")
	var ui_files: PackedStringArray = DirAccess.get_files_at("res://i18n/ui") if DirAccess.dir_exists_absolute("res://i18n/ui") else PackedStringArray()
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
			expect(ResourceLoader.exists(CJK[code]), "%s: bundled font exists (%s)" % [code, CJK[code]])
			if ResourceLoader.exists(CJK[code]):
				cjk = load(CJK[code])
		var missing := {}
		for v in (table as Dictionary).values():
			var text := str(v)
			for i in text.length():
				var c := text.unicode_at(i)
				if c <= 0x20:
					continue
				if CJK.has(code):
					if cjk == null or not cjk.has_char(c):
						missing[String.chr(c)] = true
				elif _is_latin_script(c) and not latin.any(func(f: Font) -> bool: return f.has_char(c)):
					missing[String.chr(c)] = true
		expect(missing.is_empty(), "%s: bundled fonts draw every letter (missing: %s)" % [code, "".join(missing.keys())])
	print("test_font_cover checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
