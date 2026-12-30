extends RefCounted
## Steps a text down until it fits its place, never under 16 px on the screen, and with Larger
## text taken into account. Shared approach with games/cribbage-table/scripts/hud.gd.

const Display = preload("res://scripts/kit/display.gd")
const FLOOR := 16


static func text(c: Control, words: String, base: int, wide: float, lines: int = 1, high: float = 1000.0) -> void:
	if wide <= 1.0:
		return
	var f := c.get_theme_font("font")
	while px(base - 1) >= FLOOR and not _fits(f, words, px(base), wide, lines, high):
		base -= 1
	set_px(c, base)


static func width(c: Control, words: String) -> float:
	return ceilf(c.get_theme_font("font").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x)


## The size on the screen, as the shared kit works it out (kit/display.gd): it keeps the size
## before Larger text in a meta and multiplies that whenever it is applied again.
static func px(base: int) -> int:
	return int(round(base * Display.LARGE_SCALE)) if Display.large_text else base


static func set_px(c: Control, base: int) -> void:
	c.set_meta(&"_display_px", base)
	if c.get_theme_font_size("font_size") != px(base):
		c.add_theme_font_size_override("font_size", px(base))


static func _fits(f: Font, words: String, fs: int, wide: float, lines: int, high: float) -> bool:
	if lines == 1:
		return f.get_height(fs) <= high and f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= wide
	for word in words.split(" "):
		if f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > wide:
			return false
	return f.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, wide, fs).y <= minf(high, line_height(f, words, fs) * (lines + 0.2))


## The height of a line of these letters: some scripts (Kannada, Tamil) are taller than the font says.
static func line_height(f: Font, words: String, fs: int) -> float:
	return maxf(f.get_height(fs), f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).y)
