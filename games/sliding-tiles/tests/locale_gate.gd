extends RefCounted
## Checks of one screen for the locale gate (test_locales*.gd): every text is translated, fits its
## box and the screen, buttons are 44 pt or more, the title keeps one line, fonts draw every letter.
## Not a test: it is run by test_locales*.gd, which pass themselves as `t`.

const Display = preload("res://scripts/display.gd")
const MIN_PT := 44.0


static func visible_texts(scene: Node) -> Array[Control]:
	var out: Array[Control] = []
	for c in scene.find_children("*", "Control", true, false):
		if (c is Label or c is Button) and (c as Control).is_visible_in_tree() and (c.get("text") is String) and str(c.get("text")).strip_edges() != "":
			out.append(c)
	return out


static func check_screen(t: SceneTree, scene: Node, loc: String, where: String, foreign: Dictionary, drawn: Dictionary) -> void:
	var width: float = t.root.get_visible_rect().size.x
	if not scene.sheets.is_open():
		_check_page(t, scene, loc, where)
	if Display.large_text:
		for c in visible_texts(scene):
			if c is Button:
				t.expect((c as Button).get_theme_font_size("font_size") >= 18, "%s %s: Larger text reaches \"%s\" (%d px)" % [loc, where, str(c.get("text")).left(20), (c as Button).get_theme_font_size("font_size")])
	for c in visible_texts(scene):
		var ctl := c as Control
		var text := ctl.atr(str(ctl.get("text")))
		var r := ctl.get_global_rect()
		var tag := "%s %s: \"%s\"" % [loc, where, text.left(40)]
		t.expect(r.position.x >= -1.0 and r.end.x <= width + 1.0, "%s stays on screen (x %d..%d of %d)" % [tag, int(r.position.x), int(r.end.x), int(width)])
		t.expect(ctl.get_minimum_size().x <= ctl.size.x + 1.0 and ctl.get_minimum_size().y <= ctl.size.y + 1.0, "%s fits its box" % tag)
		if c is Button and not (c as Button).disabled:
			t.expect(ctl.size.y + 0.5 >= MIN_PT and ctl.size.x + 0.5 >= MIN_PT, "%s is at least 44 pt (%dx%d)" % [tag, int(ctl.size.x), int(ctl.size.y)])
		if c is Label and (c as Label).get_line_count() > 0 and ctl.get_theme_font("font") == scene.f_display:
			t.expect((c as Label).get_line_count() == 1, "%s: the title keeps one line" % tag)
		if foreign.has(text):
			t.expect(false, "%s is translated, not English" % tag)
		check_font(t, ctl, text, tag, drawn)


## The page without a sheet: no scrolling in normal text, status line at most two rows.
static func _check_page(t: SceneTree, scene: Node, loc: String, where: String) -> void:
	if not Display.large_text and t.root.size.y >= 896:
		for sc in scene.find_children("*", "ScrollContainer", true, false):
			var scroll := sc as ScrollContainer
			if not scroll.is_visible_in_tree() or scroll.get_child_count() == 0:
				continue
			var content := scroll.get_child(0) as Control
			t.expect(content.get_combined_minimum_size().y <= scroll.size.y + 0.5, "%s %s: the page does not scroll (%d > %d)" % [loc, where, int(content.get_combined_minimum_size().y), int(scroll.size.y)])
	for c in visible_texts(scene):
		if c is Label and (c as Label).get_line_count() > 2:
			t.expect(false, "%s %s: the status line takes two lines at most: %s" % [loc, where, str(c.get("text"))])


static func check_font(t: SceneTree, ctl: Control, text: String, tag: String, drawn: Dictionary) -> void:
	var font := ctl.get_theme_font("font")
	for i in text.length():
		var ch := text.unicode_at(i)
		var seen := "%d:%d" % [font.get_instance_id(), ch]
		if ch <= 0x20 or ch == 0x200E or drawn.has(seen):
			continue
		if font.has_char(ch):
			drawn[seen] = true
			continue
		# The bundled Noto Sans SC/TC promise Han letters in Chinese; every other script comes from
		# the device and is checked on macOS only.
		var han := (ch >= 0x2E80 and ch <= 0x303F) or (ch >= 0x3400 and ch <= 0x9FFF) or (ch >= 0xFF00 and ch <= 0xFFEF)
		if not (han and TranslationServer.get_locale().begins_with("zh")) and OS.get_name() != "macOS":
			continue
		var ok := font.fallbacks.any(func(f: Font) -> bool: return f.has_char(ch))
		t.expect(ok, "%s: a font draws U+%04X" % [tag, ch])
		if ok:
			drawn[seen] = true
