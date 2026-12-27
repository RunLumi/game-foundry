extends RefCounted
## In-game languages: the supported list, each language's own name, applying a choice and
## looking up a translated string. English is the source: every player-visible string is
## its own key (i18n/src/en.json; i18n/strings.csv is built by tools/build_strings.py).

## Supported locale codes in roster order. The picker lists a language once its translation
## is loaded (available()), so a code here is not yet a promise of a translation.
const LANGS := ["en", "ar", "bg", "bn", "ca", "cs", "da", "de", "el", "es", "fa", "fi", "fil", "fr", "he", "hi", "hr", "hu", "id", "it", "ja", "ko", "ms", "nb", "nl", "pl", "pt_BR", "pt_PT", "ro", "ru", "sk", "sv", "th", "tr", "uk", "ur", "vi", "zh_CN", "zh_TW"]

## Each language named in its own script (never translated).
const NAMES := {
	"en": "English", "ar": "العربية", "bg": "Български", "bn": "বাংলা", "ca": "Català",
	"cs": "Čeština", "da": "Dansk", "de": "Deutsch", "el": "Ελληνικά", "es": "Español",
	"fa": "فارسی", "fi": "Suomi", "fil": "Filipino", "fr": "Français", "he": "עברית",
	"hi": "हिन्दी", "hr": "Hrvatski", "hu": "Magyar", "id": "Bahasa Indonesia", "it": "Italiano",
	"ja": "日本語", "ko": "한국어", "ms": "Bahasa Melayu", "nb": "Norsk bokmål", "nl": "Nederlands",
	"pl": "Polski", "pt_BR": "Português (Brasil)", "pt_PT": "Português (Portugal)", "ro": "Română",
	"ru": "Русский", "sk": "Slovenčina", "sv": "Svenska", "th": "ไทย", "tr": "Türkçe",
	"uk": "Українська", "ur": "اردو", "vi": "Tiếng Việt", "zh_CN": "中文(简体)", "zh_TW": "中文(繁體)",
}


## Translates a source string. A key with no translation, or an empty cell, reads as English.
static func t(key: String) -> String:
	return str(TranslationServer.translate(key))


## Applies a saved choice; "" follows the phone's language (Godot picks the closest match).
static func apply(code: String) -> void:
	TranslationServer.set_locale(best_match(OS.get_locale()) if code == "" else code)


## The languages the picker offers: those with a loaded translation, English always.
static func available() -> Array:
	var loaded := TranslationServer.get_loaded_locales()
	var out: Array = []
	for code in LANGS:
		if code == "en" or loaded.has(code):
			out.append(code)
	return out


## The name shown for a choice: "Phone setting" for "", otherwise the language in itself.
static func name_of(code: String) -> String:
	if code == "":
		return t("Phone setting")
	return str(NAMES.get(code, code))


## The device's locale, with the script or region decided where our tables need it.
static func best_match(os_locale: String) -> String:
	var loc := os_locale.replace("-", "_")
	match loc.split("_")[0].to_lower():
		"zh":
			var hant := loc.contains("Hant") or loc.ends_with("_TW") or loc.ends_with("_HK") or loc.ends_with("_MO")
			return "zh_TW" if hant else "zh_CN"
		"pt":
			return "pt_PT" if loc.ends_with("_PT") else "pt_BR"
		"no", "nn":
			return "nb"
		"tl":
			return "fil"
		"iw":
			return "he"
		"in":
			return "id"
	return os_locale
