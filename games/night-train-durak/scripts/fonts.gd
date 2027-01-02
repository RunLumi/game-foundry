extends RefCounted
## The two families, pinned to a weight (variable fonts must never be loaded bare), with the
## fallbacks other scripts need. One cache for the whole game.
const Look = preload("res://scripts/kit/skin.gd")
const Pal = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")

static var _cache := {}


static func display(weight: int = 600) -> Font:
	return _font(Pal.DISPLAY_FONT, weight)


static func text(weight: int = 450) -> Font:
	return _font(Pal.TEXT_FONT, weight)


static func _font(path: String, weight: int) -> Font:
	var key := "%s:%d" % [path, weight]
	if not _cache.has(key):
		_cache[key] = Look.font(path, weight, {}, {"lnum": 1})
		_refresh([_cache[key]])
	return _cache[key]


## After a change of language: every font gets the fallbacks that language needs.
static func relink() -> bool:
	return _refresh(_cache.values())


static func _refresh(fonts: Array) -> bool:
	if fonts.is_empty():
		return true
	var ok := true
	for f in fonts:
		var lead: Array = [] if not (f is FontVariation) or (f as FontVariation).base_font.resource_path == Pal.TEXT_FONT else [text(450)]
		ok = I18n.attach_fallbacks([f], true, lead) and ok
	return ok
