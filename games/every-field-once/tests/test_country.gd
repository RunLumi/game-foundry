extends SceneTree
## The country round the map (scripts/country.gd): it follows High contrast at once, the landmark stays clear of the
## bar at the top and of the map also under a notch, and the paper of the title block reaches the lower edge of the
## screen under a home indicator. Prints checks=N failures=M.

const Save = preload("res://scripts/save.gd")
const Display = preload("res://scripts/kit/display.gd")
const QaStage = preload("res://scripts/qa_stage.gd")

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		push_error("country test watchdog")
		quit(1))
	_run.call_deferred()


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _run() -> void:
	var d := Save.defaults()
	d["lang"] = "en"
	Save.write(d)
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await _frames(6)
	app.instant = true
	await _check_contrast(app)
	for inset in [[0.0, 0.0], [59.0, 34.0]]:
		app.frame.offset_top = inset[0]
		app.frame.offset_bottom = -inset[1]
		for i in range(0, 180, 7):
			QaStage.stage(app, i, 3)
			app.frame.offset_top = inset[0]
			app.frame.offset_bottom = -inset[1]
			await _frames(3)
			_check_place(app, i, inset)
	app.queue_free()
	Save.write(Save.defaults())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Switched in the settings, with the map where it was.
func _check_contrast(app) -> void:
	QaStage.stage(app, 100, 5)
	await _frames(3)
	for on in [true, false]:
		app.pages.open_menu()
		await _frames(3)
		var drawn := [0]
		var count := func() -> void: drawn[0] += 1
		app.country.draw.connect(count)
		(app.page_layer.find_child("DisplayHighContrastToggle", true, false) as BaseButton).button_pressed = on
		app.pages.close()
		await _frames(3)
		app.country.draw.disconnect(count)
		expect(Display.high_contrast == on and app.country.plain == on, "High contrast %s reaches the country" % on)
		if DisplayServer.get_name() != "headless":
			expect(drawn[0] > 0, "and it is drawn again")


func _check_place(app, i: int, inset: Array) -> void:
	var c = app.country
	var label := "map %d, insets %s" % [i, str(inset)]
	var foot: Rect2 = (app.frame.find_child("Foot", true, false) as Control).get_global_rect()
	expect(absf(foot.end.y - (app.size.y - inset[1])) < 1.0, "%s: the title block stands above the home indicator" % label)
	expect(absf(c.end - foot.position.y) < 1.0 and c.paper().end.y >= app.size.y - 0.5 and c.paper().position.y <= foot.position.y + 1.0, "%s: its paper reaches the lower edge" % label)
	var mark: Rect2 = c.mark()
	if mark.size.y > 0.0:
		var bar: Rect2 = (app.frame.find_child("Strip", true, false) as Control).get_global_rect()
		expect(not mark.intersects(bar) and not mark.intersects(c.land) and not mark.intersects(foot), "%s: the landmark (%s) is clear of the bar, the map and the title block" % [label, str(mark)])
