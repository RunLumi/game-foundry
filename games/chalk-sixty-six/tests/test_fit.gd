extends "res://tests/harness.gd"
## Fit: on a 375x667 and a 414x896 phone, on every screen, with Larger text off and on, no
## visible control passes an edge of the screen (content of a scrolling page may run below the
## fold: that is what the page scrolls for, but never sideways), every button a finger can press
## is at least 44 px both ways, the five cards of a full hand lie inside the screen with their
## corners, and the table's own parts do not lie on top of each other.
const PHONES := [Vector2i(375, 667), Vector2i(414, 896)]


func _corners(c: Control) -> Array:
	var xf := c.get_global_transform()
	return [xf * Vector2.ZERO, xf * Vector2(c.size.x, 0), xf * c.size, xf * Vector2(0, c.size.y)]


func run() -> void:
	label = "fit"
	watchdog_s = 240.0
	fresh()
	for phone: Vector2i in PHONES:
		for large in [false, true]:
			Display.set_large_text(large)
			var main: Node = await launch(phone)
			var tag := "%dx%d%s" % [phone.x, phone.y, ", larger text" if large else ""]
			var view := canvas(main)
			for screen: String in SCREENS:
				await visit(main, screen)
				if main.slate.visible:
					main.slate.find_children("PackView", "", true, false).map(func(n: Node) -> void: n.settle())
				await settle(2)
				var out: Array[String] = []
				var small: Array[String] = []
				for node in shown(main):
					var c := node as Control
					if c.size.x <= 0.0 or c.size.y <= 0.0 or c is ScrollBar:
						continue
					var lo := Vector2(INF, INF)
					var hi := Vector2(-INF, -INF)
					for p: Vector2 in _corners(c):
						lo = lo.min(p)
						hi = hi.max(p)
					var scrolled := inside_scroll(c)
					if lo.x < -1.0 or hi.x > view.x + 1.0 or (not scrolled and (lo.y < -1.0 or hi.y > view.y + 1.0)):
						out.append("%s %d,%d..%d,%d" % [describe(c), int(lo.x), int(lo.y), int(hi.x), int(hi.y)])
				for b: BaseButton in pressable(main):
					if b.size.x + 0.5 < 44.0 or b.size.y + 0.5 < 44.0:
						small.append("%s %dx%d" % [describe(b), int(b.size.x), int(b.size.y)])
				expect(out.is_empty(), "%s, %s: nothing passes the screen edge; %s" % [tag, screen, ", ".join(out.slice(0, 4))])
				expect(small.is_empty(), "%s, %s: every button is 44 px or more; %s" % [tag, screen, ", ".join(small.slice(0, 4))])
			# The table's parts keep clear of each other with a full hand.
			await visit(main, "first")
			var t: Control = main.table
			var header := (t.header as Control).get_global_rect()
			var note := (t.note as Control).get_global_rect()
			var acts := Rect2((t.actions as Control).global_position, (t.actions as Control).size)
			var top_of_hand := INF
			for id: int in main.bout.hand["hands"][0]:
				for p: Vector2 in _corners(t.cards[id]):
					top_of_hand = minf(top_of_hand, p.y)
			expect(top_of_hand >= acts.end.y - 1.0, "%s: the hand lies below the action row (%d against %d)" % [tag, int(top_of_hand), int(acts.end.y)])
			expect(note.end.y <= acts.position.y + 1.0, "%s: the note lies above the action row" % tag)
			var talon: Rect2 = t._spots["talon"]
			expect(talon.position.y >= header.end.y and talon.end.y <= note.position.y + 1.0, "%s: the pack lies between the slate's edge and the note" % tag)
			for id2: int in main.bout.hand["hands"][1]:
				for p2: Vector2 in _corners(t.cards[id2]):
					expect(p2.y >= header.end.y - 1.0 and p2.y <= talon.position.y + 1.0, "%s: the other hand lies between the slate's edge and the pack" % tag)
			# The note holds its longest line.
			var font: Font = t.status.get_theme_font("font")
			var px: int = t.status.get_theme_font_size("font_size")
			for line: String in ["You hold a higher card of that suit. You must beat it.", "The card under the pack shows trumps. A trump beats every other suit.",
					"Franz takes the trump card for the jack. Your card.", "Franz leads: Queen of diamonds. Your card.", "You draw: Queen of diamonds. Your lead.",
					"Pack sealed: 0123abcd. Your lead."]:
				var hgt := font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_CENTER, t.status.size.x, px).y
				expect(hgt <= t.status.size.y + 1.0, "%s: the note holds \"%s\" (%d px of %d)" % [tag, line.left(30), int(hgt), int(t.status.size.y)])
			await quit_scene(main)
	fresh()
