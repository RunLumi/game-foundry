extends SceneTree
## Every letter of the Latin, Cyrillic, Greek and Vietnamese translations is drawn by a
## bundled font (Lato, then the Lato Bold subset), never by a device fallback. Device
## fallbacks drew Greek with broken spacing and detached accents (Pyramid Table and
## FreeCell Table, 2026-12-19), and iOS gives no automatic fallback at all.
const I18n = preload("res://scripts/i18n.gd")
const Fallbacks = preload("res://scripts/font_fallbacks.gd")
const Look = preload("res://scripts/kit/skin.gd")
const BUNDLED := ["en", "bg", "ca", "cs", "da", "de", "el", "es", "fi", "fil", "fr", "hr", "hu", "id", "it", "ms", "nb",
	"nl", "pl", "pt_PT", "pt_BR", "ro", "ru", "sk", "sv", "tr", "uk", "vi"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var f_ui := Look.font("res://fonts/Lato-Regular.ttf", 400)
	var f_title := Look.font("res://fonts/Arvo-Bold.ttf", 700)
	TranslationServer.set_locale("el")
	Fallbacks.attach([f_ui, f_title])
	var ui := load("res://fonts/Lato-Regular.ttf") as Font
	var lato := load(Fallbacks.LATIN_EXT) as Font
	expect(f_ui.fallbacks.size() > 0 and f_ui.fallbacks[0] == lato, "the UI font falls back to the bundled Lato subset first")
	expect(f_title.fallbacks.size() > 0 and f_title.fallbacks[0] == lato, "titles fall back to the bundled Lato subset first")
	for code in BUNDLED:
		var path := "res://i18n/src/%s.json" % code
		var table: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not (table is Dictionary):
			expect(false, "%s parses" % path)
			continue
		var missing := {}
		for v in (table as Dictionary).values():
			var text := str(v)
			for i in text.length():
				var c := text.unicode_at(i)
				if c <= 0x20 or c == 0x2009 or c == 0x202F or c == 0x200F or c == 0x200E:
					continue
				if c >= 0x2660 and c <= 0x2667:
					continue  # suit symbols (also in English): drawn as symbols, not letters
				if not (ui.has_char(c) or lato.has_char(c)):
					missing[String.chr(c)] = true
		expect(missing.is_empty(), "%s: bundled fonts draw every letter (missing: %s)" % [code, "".join(missing.keys())])
	for pair in [["zh_CN", "zh"], ["zh_TW", "zh_Hant"]]:
		var font := load(Fallbacks.BUNDLED_CJK[pair[1]]) as Font
		var gone := {}
		for v in (JSON.parse_string(FileAccess.get_file_as_string("res://i18n/src/%s.json" % pair[0])) as Dictionary).values() + [I18n.NAMES[pair[0]]]:
			for ch in str(v):
				if ch != " " and not font.has_char(ch.unicode_at(0)):
					gone[ch] = true
		expect(gone.is_empty(), "%s: the bundled Chinese font draws every character (missing: %s)" % [pair[0], "".join(gone.keys())])
	for pair in [["zh-Hant-HK", "zh_TW"], ["zh_CN", "zh_CN"], ["zh-Hans_SG", "zh_CN"], ["pt_AO", "pt_BR"], ["pt_PT", "pt_PT"], ["nn_NO", "nb"], ["de_AT", "de_AT"]]:
		expect(I18n.best_match(pair[0]) == pair[1], "a phone set to %s gets %s" % pair)
	print("test_font_cover: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
