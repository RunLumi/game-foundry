extends RefCounted
## Kitchen Table Cassino languages. The string table is i18n/strings.csv, built from
## i18n/ui/*.json by tools/i18n_build.py. The player's choice is saved with the game; ""
## follows the device language. A device set to a language the game does not ship shows
## English. Bitter and Commissioner cover Latin; Commissioner also Greek and Cyrillic; other
## scripts get explicit fallbacks, because Godot's automatic system fallback draws nothing on
## iOS. Loader adapted from games/spades-table/scripts/i18n.gd.

## [Godot locale, name of the language in that language]: English plus the factory's 35.
const LANGS := [
	["en", "English"], ["ar", "العربية"], ["bg", "Български"], ["ca", "Català"],
	["cs", "Čeština"], ["da", "Dansk"], ["de", "Deutsch"], ["el", "Ελληνικά"],
	["es", "Español (España)"], ["es_MX", "Español (Latinoamérica)"], ["fi", "Suomi"],
	["fr", "Français"], ["fr_CA", "Français (Canada)"], ["he", "עברית"], ["hi", "हिन्दी"],
	["hr", "Hrvatski"], ["hu", "Magyar"], ["id", "Bahasa Indonesia"], ["it", "Italiano"],
	["ja", "日本語"], ["ko", "한국어"], ["ms", "Bahasa Melayu"], ["nb", "Norsk"],
	["nl", "Nederlands"], ["pl", "Polski"], ["pt", "Português (Portugal)"], ["pt_BR", "Português (Brasil)"],
	["ro", "Română"], ["ru", "Русский"], ["sk", "Slovenčina"], ["sv", "Svenska"], ["th", "ไทย"],
	["tr", "Türkçe"], ["uk", "Українська"], ["zh_Hans", "简体中文"], ["zh_Hant", "繁體中文"],
]

const CJK_FAMILIES := {
	"ja": ["Hiragino Sans", "Hiragino Kaku Gothic ProN", "Noto Sans CJK JP", "Noto Sans JP"],
	"ko": ["Apple SD Gothic Neo", "Noto Sans CJK KR", "Noto Sans KR"],
	"zh_Hant": ["Heiti TC", "Hiragino Sans GB", "STHeiti", "Noto Sans CJK TC", "Noto Sans TC", "Droid Sans Fallback"],
	"zh": ["Heiti SC", "Hiragino Sans GB", "STHeiti", "Noto Sans CJK SC", "Noto Sans SC", "Droid Sans Fallback"],
}
## Subsets of Noto Sans SC/TC built by tools/make_cjk_fonts.py after translation; skipped
## until they exist.
const BUNDLED_CJK := {
	"zh": "res://fonts/NotoSansSC-Cassino.ttf",
	"zh_Hant": "res://fonts/NotoSansTC-Cassino.ttf",
}
const WIDE_LATIN := "res://fonts/Commissioner-Variable.ttf"
const RTL := ["ar", "he"]

static var _device_fonts: Array[Font] = []
static var _device_for := ""


static func t(text: String) -> String:
	return String(TranslationServer.translate(text))


static func apply(lang: String) -> void:
	TranslationServer.set_locale(lang if is_known(lang) else device_locale())


static func is_known(lang: String) -> bool:
	return LANGS.any(func(p: Array) -> bool: return p[0] == lang)


## The languages the picker offers: English plus every language whose table ships.
static func offered() -> Array:
	var loaded := TranslationServer.get_loaded_locales()
	return LANGS.filter(func(p: Array) -> bool: return p[0] == "en" or p[0] in loaded)


static func device_locale() -> String:
	return best_match(OS.get_locale())


static func best_match(os_locale: String) -> String:
	var loc := os_locale.replace("-", "_")
	var lang := loc.split("_")[0].to_lower()
	if lang == "zh":
		var hant := loc.contains("Hant") or loc.ends_with("_TW") or loc.ends_with("_HK") or loc.ends_with("_MO")
		return "zh_Hant" if hant else "zh_Hans"
	if lang == "no" or lang == "nn":
		return "nb"
	if lang == "iw":
		return "he"
	if lang == "in":
		return "id"
	if lang == "es":
		return "es" if loc == "es" or loc.ends_with("_ES") else "es_MX"
	if lang == "pt":
		return "pt" if loc.ends_with("_PT") else "pt_BR"
	if lang == "fr":
		return "fr_CA" if loc.ends_with("_CA") else "fr"
	return lang if is_known(lang) else "en"


static func direction() -> Control.LayoutDirection:
	var lang := TranslationServer.get_locale().split("_")[0]
	return Control.LAYOUT_DIRECTION_RTL if lang in RTL else Control.LAYOUT_DIRECTION_LTR


static func cjk_key(locale: String) -> String:
	if locale.begins_with("ja"):
		return "ja"
	if locale.begins_with("ko"):
		return "ko"
	if locale.begins_with("zh_Hant") or locale in ["zh_TW", "zh_HK", "zh_MO"]:
		return "zh_Hant"
	return "zh"


## Gives `fonts` fallbacks that draw the current language. Returns false when it still cannot
## be drawn: the caller then shows English rather than blank text.
static func attach_fallbacks(fonts: Array, with_names: bool = false) -> bool:
	var locale := TranslationServer.get_locale()
	var key := cjk_key(locale)
	var order: Array = [key] if BUNDLED_CJK.has(key) else []
	for other in BUNDLED_CJK:
		if other != key:
			order.append(other)
	var bundled: Array[Font] = []
	for k in order:
		if ResourceLoader.exists(BUNDLED_CJK[k]):
			bundled.append(load(BUNDLED_CJK[k]))
	var chinese := locale.begins_with("zh")
	var chain: Array[Font] = []
	if ResourceLoader.exists(WIDE_LATIN):
		chain.append(load(WIDE_LATIN))
	if chinese:
		chain.append_array(bundled)
	var names: Array = CJK_FAMILIES[key].duplicate()
	for other in CJK_FAMILIES:
		if other != key:
			names.append_array(CJK_FAMILIES[other])
	var cjk := SystemFont.new()
	cjk.font_names = PackedStringArray(names)
	chain.append(cjk)
	var sample := translated_sample() + (names_sample() if with_names else "")
	var base: Font = (fonts[0] as Font).duplicate()
	base.fallbacks = []
	var cache_key := locale + ("+names" if with_names else "")
	if _device_for != cache_key:
		_device_fonts = device_fonts_for(base, chain, sample)
		_device_for = cache_key
	chain.append_array(_device_fonts)
	if not chinese:
		chain.append_array(bundled)
	for f in fonts:
		(f as Font).fallbacks = chain
	return locale.begins_with("en") or renders(fonts[0], translated_sample())


static func device_fonts_for(base: Font, known: Array[Font], text: String) -> Array[Font]:
	var found: Array[Font] = []
	var tried := {}
	for i in text.length():
		var c := text.unicode_at(i)
		if c <= 0x20 or base.has_char(c) or known.any(func(f: Font) -> bool: return f.has_char(c)) \
				or found.any(func(f: Font) -> bool: return f.has_char(c)):
			continue
		for path in OS.get_system_font_path_for_text("sans-serif", String.chr(c)):
			if path.get_file().begins_with("LastResort") or tried.has(path):
				continue
			tried[path] = true
			var probe := FontFile.new()
			if probe.load_dynamic_font(path) != OK:
				continue
			var bytes := FileAccess.get_file_as_bytes(path)
			var best: FontFile = null
			for face in probe.get_face_count():
				var font := FontFile.new()
				font.set_face_index(0, face)
				font.data = bytes
				if font.has_char(c) and (best == null or _off_regular(font) < _off_regular(best)):
					best = font
			if best != null:
				found.append(best)
				break
	return found


static func _off_regular(font: FontFile) -> int:
	return absi(font.font_weight - 400) + absi(font.font_stretch - 100)


static func renders(font: Font, text: String) -> bool:
	for i in text.length():
		var c := text.unicode_at(i)
		if c <= 0x20 or font.has_char(c):
			continue
		if not font.fallbacks.any(func(f: Font) -> bool: return f.has_char(c)):
			return false
	var visible := text.replace(" ", "").replace("\n", "").length()
	return visible == 0 or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x / visible > 6.0


static func translated_sample() -> String:
	var table := TranslationServer.get_translation_object(TranslationServer.get_locale())
	return "" if table == null else "".join(table.get_translated_message_list())


static func names_sample() -> String:
	return "".join(LANGS.map(func(p: Array) -> String: return p[1]))
