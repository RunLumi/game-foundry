extends SceneTree
## Contrast of the palette (palette.gd), checked pair by pair for every hour of the night. Text on
## the page: muted and cream at least 4.5:1, the warning colour at least 3:1. The lamp's light
## against a dark square: at least 1.8:1 against the far light and 2.5:1 against the near light.
## Cream on the house, ink on the window and ink on the lamp: 7:1. The cross on every dark square
## is cream at 3:1 or better; an ink cross on the far light is 3:1 or better. A failing pair is
## printed with its value; the palette and the limits are not changed here.
const P = preload("res://scripts/palette.gd")
const Display = preload("res://scripts/display.gd")

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _ratio(a: Color, b: Color) -> float:
	return Display.ratio(a, b)


func _run() -> void:
	for hour in P.HOURS.size():
		var page: Color = P.HOURS[hour]["page"]
		var square: Color = P.HOURS[hour]["square"]
		var tag := "hour %d" % hour
		var muted := _ratio(P.MUTED, page)
		var cream := _ratio(P.CREAM, page)
		var warn := _ratio(P.WARN, page)
		expect(muted >= 4.5, "%s: MUTED on the page is 4.5:1 or more (%.2f)" % [tag, muted])
		expect(cream >= 4.5, "%s: CREAM on the page is 4.5:1 or more (%.2f)" % [tag, cream])
		expect(warn >= 3.0, "%s: WARN on the page is 3:1 or more (%.2f)" % [tag, warn])
		var far := _ratio(square, P.LIT_FAR)
		var near := _ratio(square, P.LIT_NEAR)
		expect(far >= 1.8, "%s: dark square against LIT_FAR is 1.8:1 or more (%.2f)" % [tag, far])
		expect(near >= 2.5, "%s: dark square against LIT_NEAR is 2.5:1 or more (%.2f)" % [tag, near])
		var cross := _ratio(P.CREAM, square)
		expect(cross >= 3.0, "%s: CREAM cross on the dark square is 3:1 or more (%.2f)" % [tag, cross])
	var house := _ratio(P.CREAM, P.HOUSE)
	expect(house >= 7.0, "CREAM on HOUSE is 7:1 or more (%.2f)" % house)
	var window := _ratio(P.INK, P.WINDOW)
	expect(window >= 7.0, "INK on WINDOW is 7:1 or more (%.2f)" % window)
	var lamp := _ratio(P.INK, P.LAMP)
	expect(lamp >= 7.0, "INK on LAMP is 7:1 or more (%.2f)" % lamp)
	var ink_cross := _ratio(P.INK, P.LIT_FAR)
	expect(ink_cross >= 3.0, "INK cross on LIT_FAR is 3:1 or more (%.2f)" % ink_cross)
	print("test_colours checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
