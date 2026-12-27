extends RefCounted
## Font fallbacks for the current language. Fraunces (titles, numbers) has Latin only and
## Nunito (UI) has no Greek. Bundled fonts come before the system ones: Nunito for Cyrillic
## and Vietnamese titles, then a Greek subset of Lato (SIL OFL, fonts/OFL-Lato.txt), so no
## letter falls to a device font with broken spacing. Chinese has bundled subsets too (Noto Sans
## SC/TC, fonts/OFL-NotoSansCJK.txt, cut by tools/make_cjk_fonts.py), because iOS gives Godot no
## readable Chinese font. Every other script takes the device fonts that hold its letters.

const I18n = preload("res://scripts/i18n.gd")
const GREEK_REGULAR := "res://fonts/Lato-Greek-Regular.ttf"
const GREEK_BOLD := "res://fonts/Lato-Greek-Bold.ttf"
const CHINESE := {"zh_CN": "res://fonts/NotoSansSC-FreeCell.ttf", "zh_TW": "res://fonts/NotoSansTC-FreeCell.ttf"}

static var _device_fonts: Array[Font] = []
static var _device_for := ""


## Returns false when the current language still cannot be drawn: the caller then shows English
## rather than blank text. with_names: also cover every language's own name (the picker).
static func apply(f_title: Font, f_num: Font, f_ui: Font, f_ui_bold: Font, with_names: bool = false) -> bool:
	var loc := TranslationServer.get_locale()
	var chinese := I18n.cjk_key(loc) if loc.begins_with("zh") else ""
	var last: Array[Font] = []
	for code in CHINESE:
		if code != chinese:
			last.append(load(CHINESE[code]) as Font)
	for pair in [[f_title, 700], [f_num, 700], [f_ui, 400], [f_ui_bold, 700], [ThemeDB.fallback_font, 400]]:
		if pair[0] is Font:
			(pair[0] as Font).fallbacks = I18n.fallbacks(loc, pair[1])
			if chinese != "":
				_prepend(pair[0], [load(CHINESE[chinese])])
	var greek := load(GREEK_REGULAR) as Font
	var greek_bold := load(GREEK_BOLD) as Font
	_prepend(f_ui, [greek])
	_prepend(f_ui_bold, [greek_bold])
	_prepend(f_title, [f_ui_bold, greek_bold])
	_prepend(f_num, [f_ui_bold, greek_bold])
	if DisplayServer.get_name() == "headless":
		return true  # no device fonts to look up; tests measure with the bundled ones
	var text := _table_text(loc)
	var sample := text + ("".join(I18n.NAMES.values()) if with_names else "")
	var key := loc + ("+names" if with_names else "")
	if key != _device_for:
		# has_char() also searches a font's fallbacks, so look for missing letters with bare fonts.
		var known: Array[Font] = [load("res://fonts/Nunito-Variable.ttf"), greek]
		known.append_array(f_ui.fallbacks.slice(1))
		if chinese == "":  # Chinese faces stay last, so Japanese keeps its own letterforms
			known.append_array(last)
		_device_fonts = device_fonts_for(load("res://fonts/Nunito-Variable.ttf"), known, sample)
		_device_for = key
	for f in [f_title, f_num, f_ui, f_ui_bold]:
		var chain: Array[Font] = (f as Font).fallbacks.duplicate()
		chain.append_array(_device_fonts)
		chain.append_array(last)
		(f as Font).fallbacks = chain
	return text == "" or renders(f_ui, text)


## Every text of the language on screen; "" for English, which the bundled fonts always draw.
static func _table_text(loc: String) -> String:
	if loc.begins_with("en"):
		return ""
	var table := TranslationServer.get_translation_object(loc)
	return "" if table == null else "".join(table.get_translated_message_list())


static func _prepend(f: Font, first: Array) -> void:
	if f == null:
		return
	var chain: Array[Font] = []
	for g in first:
		if g is Font:
			chain.append(g)
	chain.append_array(f.fallbacks)
	f.fallbacks = chain


## Godot's automatic system-font fallback draws nothing on iOS, so load the device fonts
## that cover the text and attach them explicitly. Collections (.ttc) hold several faces;
## keep the face with the letter.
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
				continue  # LastResort draws placeholder boxes, not letters
			tried[path] = true
			var probe := FontFile.new()
			if probe.load_dynamic_font(path) != OK:
				continue
			# Some collections start with a Black or Thin face: keep the one nearest regular.
			# The face index must be set before the data, or every face reads as face 0.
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


## True when the font or one of its fallbacks draws every letter of `text`, with real
## width (some iOS fonts claim Sinhala letters but draw them with none).
static func renders(font: Font, text: String) -> bool:
	for i in text.length():
		var c := text.unicode_at(i)
		if c <= 0x20 or font.has_char(c):
			continue
		if not font.fallbacks.any(func(f: Font) -> bool: return f.has_char(c)):
			return false
	var visible := text.replace(" ", "").replace("\n", "").length()
	return visible == 0 or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x / visible > 6.0
