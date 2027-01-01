extends SceneTree
## Colour pairs (scripts/palette.gd), in both looks. Text is at least 4.5:1 on its surface. What the player
## must see to play is at least 3:1 against what it lies on: the lane against every crop (its chalk or its dark
## edge), a milestone's number on its stone and the stone against every crop, every crop's pattern against
## high contrast's plain ground, the marks for a problem, a hint and a chosen square against the land. A
## crop's own pattern must show on it (1.5:1), and no two crops share a pattern: field_map.gd draws six
## different ones. Both looks have the same tokens. Prints checks=N failures=M.

const Palette = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")

const TEXT := [["ink", "ground"], ["ink", "panel"], ["ink", "strip"], ["soft", "ground"], ["soft", "panel"], ["on_main", "main"], ["stone_ink", "stone"]]
## Single marks: [what, on what].
const MARKS := [["ink", "panel"], ["main", "ground"], ["main", "panel"], ["lane", "lane_edge"], ["stone", "stone_ink"], ["ink", "plain"], ["alarm", "alarm_back"], ["hint", "hint_back"],
	["lane", "hedge"], ["alarm", "plain"], ["hint", "plain"]]

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(20.0)
	watchdog.timeout.connect(func() -> void:
		push_error("looks test watchdog")
		quit(1))
	expect(Palette.LOOKS == ["auto", "day", "night"], "three looks: automatic, by day, by moonlight")
	expect(Palette.tokens("day") == Palette.DAY and Palette.tokens("night") == Palette.NIGHT, "each look has its colours")
	expect(Palette.tokens("auto") in [Palette.DAY, Palette.NIGHT] and Palette.tokens("nonsense") == Palette.DAY, "automatic is one of the two; anything else is day")
	var day_keys: Array = Palette.DAY.keys()
	var night_keys: Array = Palette.NIGHT.keys()
	day_keys.sort()
	night_keys.sort()
	expect(day_keys == night_keys, "both looks have the same tokens")
	var used := RegEx.create_from_string("pal\\[\"([a-z_0-9]+)\"\\]")
	var found := 0
	for dir in ["res://scripts", "res://art"]:
		for file in DirAccess.get_files_at(dir):
			if file.ends_with(".gd"):
				for m in used.search_all(FileAccess.get_file_as_string(dir + "/" + file)):
					found += 1
					expect(Palette.DAY.has(m.get_string(1)) and Palette.NIGHT.has(m.get_string(1)), "%s uses the colour \"%s\", which both looks have" % [file, m.get_string(1)])
	expect(found > 40, "the colours the scripts use were found (%d)" % found)
	expect(Palette.CROPS == 6, "six crops")
	# The order of drawing: milestones last, so that no band, ring or diamond hides one.
	var FieldMap = load("res://scripts/field_map.gd")
	var src := FileAccess.get_file_as_string("res://scripts/field_map.gd")
	var draw := src.substr(src.find("func _draw()"), src.find("func _land(") - src.find("func _draw()"))
	expect(draw.find("_marks_under()") >= 0 and draw.find("_marks_under()") < draw.find("_lane(hc)") and draw.find("_lane(hc)") < draw.find("_marks_over()") and draw.find("_marks_over()") < draw.find("_stones()"), "field_map.gd draws the milestones after the lane and every mark")
	expect(draw.find("_stones()") < draw.find("_draw_cart()"), "only the cart may pass over a milestone")
	# High contrast: the lane is the heaviest thing on the map, in the ink of the look on its plain fields.
	var high: Array = FieldMap.LANE_HIGH
	expect(high.size() == 3 and high[1][0] == "ink" and high[0][0] == "plain" and high[2][0] == "plain", "high contrast fills the lane with ink, with a clear rim and a fine middle line")
	expect(high[1][1] - high[2][1] >= 2.0 * FieldMap.HEDGE_WIDE - 0.02 and high[1][1] > FieldMap.HEDGE_WIDE * 2.0, "its ink is at least twice as broad as a hedge (%.2f against %.2f)" % [high[1][1], FieldMap.HEDGE_WIDE])
	expect(high[0][1] > high[1][1] + 0.06, "and the rim keeps it clear of hedges and patterns")
	expect(FieldMap.LANE[0][0] == "lane_edge" and FieldMap.LANE[1][0] == "lane" and FieldMap.LANE[0][1] > FieldMap.LANE[1][1], "otherwise it is chalk with a dark edge")
	expect(src.contains("for pass_ in (LANE_HIGH if hc else LANE):"), "and _lane() uses these layers")
	var map_src := FileAccess.get_file_as_string("res://scripts/field_map.gd")
	for crop in ["0:  # pasture", "1:  # barley", "2:  # plough", "3:  # orchard", "4:  # stubble", "_:  # meadow"]:
		expect(map_src.contains("\t\t" + crop), "field_map.gd draws a pattern of its own for crop %s" % crop)
	for name in ["day", "night"]:
		var pal: Dictionary = Palette.DAY if name == "day" else Palette.NIGHT
		for key in pal:
			expect(pal[key] is Color, "%s: %s is a colour" % [name, key])
		for pair in TEXT:
			var ratio := Look.contrast(pal[pair[0]], pal[pair[1]])
			expect(ratio >= 4.5, "%s: text %s on %s is %.2f:1, need 4.5" % [name, pair[0], pair[1], ratio])
		for pair in MARKS:
			var ratio2 := Look.contrast(pal[pair[0]], pal[pair[1]])
			expect(ratio2 >= 3.0, "%s: mark %s on %s is %.2f:1, need 3" % [name, pair[0], pair[1], ratio2])
		var lightest := 0.0
		for k in Palette.CROPS:
			var crop: Color = pal["crop%d" % k]
			var sunny: Color = crop.lerp(pal["sun"], 0.28)
			for ground in [crop, sunny]:
				# outlined marks: one of the two colours must stand out from the ground
				expect(maxf(Look.contrast(pal["lane"], ground), Look.contrast(pal["lane_edge"], ground)) >= 3.0, "%s: the lane shows on crop %d" % [name, k])
				expect(maxf(Look.contrast(pal["stone"], ground), Look.contrast(pal["stone_ink"], ground)) >= 3.0, "%s: a milestone shows on crop %d" % [name, k])
				expect(maxf(Look.contrast(pal["alarm"], ground), Look.contrast(pal["alarm_back"], ground)) >= 3.0, "%s: a problem's mark shows on crop %d" % [name, k])
				expect(maxf(Look.contrast(pal["hint"], ground), Look.contrast(pal["hint_back"], ground)) >= 3.0, "%s: the hint's band shows on crop %d" % [name, k])
				expect(Look.contrast(pal["lane"], ground) > 1.0 and _lum(pal["lane"]) > _lum(ground), "%s: the lane is lighter than crop %d" % [name, k])
				lightest = maxf(lightest, _lum(ground))
			expect(Look.contrast(pal["mark%d" % k], crop) >= 1.5, "%s: the pattern of crop %d shows on it (%.2f:1)" % [name, k, Look.contrast(pal["mark%d" % k], crop)])
			expect(Look.contrast(pal["hedge"], crop) >= 1.5, "%s: the hedge shows beside crop %d (%.2f:1)" % [name, k, Look.contrast(pal["hedge"], crop)])
			for other in range(k + 1, Palette.CROPS):
				expect(pal["crop%d" % k] != pal["crop%d" % other], "%s: crops %d and %d are not the same colour" % [name, k, other])
		expect(_lum(pal["lane"]) > lightest and _lum(pal["lane"]) >= _lum(pal["hedge"]), "%s: the lane is the lightest thing on the land" % name)
		expect(Look.contrast(pal["ink"], pal["plain"]) >= 7.0, "%s: high contrast's patterns and hedges are at least 7:1 on its plain fields (%.2f)" % [name, Look.contrast(pal["ink"], pal["plain"])])
		expect(Look.contrast(pal["lane"], pal["lane_edge"]) >= 7.0, "%s: the lane and its edge are at least 7:1" % name)
		expect(pal["ground"].a == 1.0 and pal["panel"].a == 1.0 and pal["strip"].a == 1.0, "%s: surfaces under text are solid" % name)
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _lum(c: Color) -> float:
	return Look.contrast(c, Color.BLACK)
