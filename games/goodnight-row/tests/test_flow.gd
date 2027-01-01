extends SceneTree
## Playing through main.gd's own moves on the real scene: the first house, presses, undo, starting again, the hint
## (also for a press that was to no purpose), the three ways a house goes to sleep, the way along the row, leaving
## and coming back, a finger on the real buttons, every one of the 180 houses done by the hint alone in exactly its
## fewest presses, and 3,000 random moves that must never break a rule. Prints checks=N failures=M.

const Save = preload("res://scripts/save.gd")
const Lights = preload("res://scripts/lights.gd")
const Houses = preload("res://scripts/houses.gd")
const Words = preload("res://scripts/words.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")

const RANDOM_MOVES := 3000

var checks := 0
var failures := 0
var app = null


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 30:
			print("FAIL: ", what)


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		push_error("flow test watchdog")
		quit(1))
	_run.call_deferred()


func _open() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	for _k in 5:
		await process_frame


func _close() -> void:
	app.queue_free()
	await process_frame


func _run() -> void:
	Display.clear_saved()
	if FileAccess.file_exists(Save.PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	root.size = Vector2i(390, 844)
	await _open()
	await first_launch()
	presses_count()
	undo_and_again()
	hints()
	astray()
	three_ways_to_sleep()
	along_the_row()
	await coming_back()
	await asleep_when_reopened()
	await the_sentence_is_true_later()
	the_row_shows_today()
	the_first_frame()
	await a_real_finger()
	await the_moon_rises()
	random_moves()
	every_house_with_the_hint()
	await _close()
	Save.write(Save.defaults())
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _n() -> int:
	return int(app.house["front"]["n"])


func _way() -> int:
	return Lights.shortest(app.house["front"], app.lit)


func _lowest(bits: int) -> int:
	for i in 62:
		if bits >> i & 1:
			return i
	return -1


## A window that no shortest way from here presses.
func _idle_window() -> int:
	var way := _way()
	for w in _n():
		if not way >> w & 1:
			return w
	return -1


## Presses every window of a shortest way, as the player would.
func _press_the_way() -> void:
	var way := _way()
	for w in _n():
		if way >> w & 1:
			app.on_press(w)


func _names_fit() -> bool:
	for i in app.house_view.buttons.size():
		if app.house_view.buttons[i].accessibility_name != Words.window(app, i):
			return false
	return app.house_view.buttons.size() == _n()


func first_launch() -> void:
	expect(app.index == 0 and app.pressed == 0 and app.presses == 0 and not app.solved, "the first launch shows the first house, untouched")
	expect(app.lit == int(Houses.all()[0]["start"]) and Lights.count(app.lit) == 5, "five windows are lit")
	expect(app.sentence.text == Words.FIRST, "it says what to do: %s" % app.sentence.text)
	expect(app.sign_btn.text == "Cottage Lane · 1", "the sign names the house: %s" % app.sign_btn.text)
	expect(app.house_view.buttons.size() == 9 and _names_fit(), "nine windows, each with its words for a screen reader")
	expect(app.house_view.buttons[4].accessibility_name == "Row 2, column 2, light on", "the middle one reads: %s" % app.house_view.buttons[4].accessibility_name)
	expect(app.undo_btn.visible and app.undo_btn.disabled and app.again_btn.disabled and app.hint_btn.visible and not app.next_btn.visible, "nothing to undo yet, and no way on")
	app.house_view.buttons[4].pressed.emit()
	expect(app.solved and app.lit == 0 and app.presses == 1 and app.pressed == 1 << 4, "one press in the middle and the house is dark")
	expect(app.last_grade == Save.FEWEST and app.data["done"] == {"0": Save.FEWEST}, "in the fewest presses (%s)" % str(app.data["done"]))
	expect(app.sentence.text == Words.GOODNIGHT_FEWEST, "it says goodnight: %s" % app.sentence.text)
	expect(app.next_btn.visible and app.next_btn.text == "Next house" and not app.undo_btn.visible and not app.hint_btn.visible and app.again_btn.visible, "the way on is there, undo and the hint are gone")
	expect(app.house_view.solved and app.house_view.moon == 1.0, "the moon is out")
	expect(app.house_view.buttons.all(func(b: Button) -> bool: return b.disabled), "a sleeping house takes no presses")
	expect(app.house_view.buttons[4].accessibility_name == "Row 2, column 2, shutters closed, pressed", "the middle one reads: %s" % app.house_view.buttons[4].accessibility_name)
	# The count of finished houses goes on from the review request's own count, which outlives a lost save.
	expect(app.data["finished"] >= 1 and app.data["finished"] == app.review.completions(), "a house finished is counted (%d)" % app.data["finished"])
	app.on_press(0)
	app.on_hint()
	app.on_undo()
	expect(app.solved and app.presses == 1 and app.pressed == 1 << 4, "a sleeping house holds still")
	app.next_btn.pressed.emit()
	await process_frame
	expect(app.index == 1 and not app.solved and app.presses == 0, "Next house goes on to the second")
	expect(app.sentence.text == Words.SECOND and app.sign_btn.text == "Cottage Lane · 2", "which has its own first sentence: %s" % app.sentence.text)
	expect(app.data["boards"] == {"0": [1 << 4, 1]}, "the first house is kept as it was left (%s)" % str(app.data["boards"]))


## Every press counts, also the one that takes a press back; the pots show the odd ones.
func presses_count() -> void:
	QaStage.stage(app, 40, 0)
	var par := int(app.house["par"])
	var start := int(app.house["start"])
	expect(app.index == 40 and app.sentence.text == Words.COUNT % [0, par], "a later house counts from the start: %s" % app.sentence.text)
	var w := _idle_window()
	app.on_press(w)
	expect(app.pressed == 1 << w and app.presses == 1 and app.lit == start ^ int(app.house["front"]["toggle"][w]), "a press switches the window and its neighbours")
	expect(app.house_view.marks == 1 << w and app.house_view.lit == app.lit, "the picture shows it, with a flower pot")
	expect(app.house_view.buttons[w].accessibility_name.contains("pressed"), "the screen reader hears it: %s" % app.house_view.buttons[w].accessibility_name)
	app.on_press(w)
	expect(app.pressed == 0 and app.presses == 2 and app.lit == start, "pressed again, the house is as it was, and two presses are counted")
	expect(app.sentence.text == Words.COUNT % [2, par] and app.house_view.marks == 0, "the sentence counts both: %s" % app.sentence.text)
	app.on_press(-1)
	app.on_press(_n())
	expect(app.presses == 2 and app.pressed == 0, "a press where no window is does nothing")
	app.presses = Save.MOST_PRESSES
	app.on_press(w)
	expect(app.presses == Save.MOST_PRESSES and app.pressed == 0, "the count stops at its limit")


func undo_and_again() -> void:
	QaStage.stage(app, 40, 0)
	expect(app.undo_btn.disabled and app.again_btn.disabled, "nothing to undo yet")
	var a := _idle_window()
	var b := _lowest(_way())
	app.on_press(a)
	app.on_press(b)
	expect(app.pressed == (1 << a | 1 << b) and app.presses == 2 and not app.undo_btn.disabled and not app.again_btn.disabled, "two presses")
	app.on_undo()
	expect(app.pressed == 1 << a and app.presses == 1, "undo takes the last press and its count back")
	expect(app.lit == Lights.lights(app.house["front"], app.house["start"], app.pressed), "and the lights with it")
	app.on_press(a)
	expect(app.pressed == 0 and app.presses == 2, "a press taken back by hand is counted")
	app.on_undo()
	expect(app.pressed == 1 << a and app.presses == 1, "and undone like any other")
	app.on_press(b)
	app.on_again()
	expect(app.pressed == 0 and app.presses == 0 and app.lit == int(app.house["start"]) and app.again_btn.disabled, "start again: the house as it first stood")
	expect(not app.data["boards"].has("40"), "and nothing is kept for it")
	expect(not app.undo_btn.disabled, "that can be undone")
	app.on_undo()
	expect(app.pressed == (1 << a | 1 << b) and app.presses == 2 and app.data["boards"]["40"] == [1 << a | 1 << b, 2], "undo brings the pressed windows and the count back")
	app.on_again()
	app.on_again()
	app.on_undo()
	expect(app.presses == 2, "start again twice is once")
	app.on_undo()
	app.on_undo()
	expect(app.pressed == 0 and app.presses == 0 and app.undo_btn.disabled, "back to the beginning")
	app.on_undo()
	expect(app.pressed == 0 and app.presses == 0, "and no further")
	# The helped flag goes back and forth with the press the hint made.
	app.on_hint()
	app.on_hint()
	expect(app.presses == 1 and app.data["helped"].has("40"), "the hint pressed a window: the house counts as helped")
	app.on_undo()
	expect(app.presses == 0 and not app.data["helped"].has("40"), "undo takes the help back with the press")
	app.on_hint()
	app.on_hint()
	app.on_press(a)
	app.on_undo()
	expect(app.presses == 1 and app.data["helped"].has("40"), "undoing a later press leaves the help standing")
	app.on_again()
	expect(not app.data["helped"].has("40") and app.presses == 0, "start again forgets the help")
	app.on_undo()
	expect(app.data["helped"].has("40") and app.presses == 1, "and undo remembers it")
	# After the house sleeps, start again cannot be undone.
	QaStage.stage(app, 40, 0)
	_press_the_way()
	expect(app.solved, "done")
	app.on_again()
	expect(not app.solved and app.presses == 0 and app.past.is_empty() and app.undo_btn.disabled, "a sleeping house started again is awake, with nothing to undo")
	expect(app.undo_btn.visible and app.hint_btn.visible and not app.next_btn.visible and app.last_grade == 0, "and the buttons are back")
	expect(app.data["done"]["40"] == Save.FEWEST, "what was done stays done")
	app.on_undo()
	expect(not app.solved and app.presses == 0, "undo does not put it back to sleep")
	# More steps than are remembered.
	for _k in app.PAST + 20:
		app.on_press(a)
	expect(app.past.size() == app.PAST, "at most %d steps are remembered" % app.PAST)


func hints() -> void:
	QaStage.stage(app, 52, 0)
	var par := int(app.house["par"])
	var way := _way()
	expect(app.ring == -1 and not app.hint_btn.on, "no hint yet")
	app.hint_btn.pressed.emit()
	expect(app.ring >= 0 and bool(way >> app.ring & 1), "the hint rings a window of a shortest way")
	expect(app.ring == _lowest(way), "the first one in reading order")
	expect(app.ring_left == Lights.count(way) and app.ring_left == par, "and counts the presses left (%d of %d)" % [app.ring_left, par])
	expect(app.pressed == 0 and app.presses == 0 and app.data["helped"].is_empty(), "nothing is pressed yet")
	expect(app.sentence.text == Words.HINT % par, "it says so: %s" % app.sentence.text)
	expect(app.hint_btn.on and app.house_view.ring == app.ring, "the lantern is lit and the frame is drawn")
	expect(app.house_view.buttons[app.ring].accessibility_name.ends_with("the hint points here") and _names_fit(), "the screen reader hears where")
	var at: int = app.ring
	app.hint_btn.pressed.emit()
	expect(app.pressed == 1 << at and app.presses == 1 and app.ring == -1, "asked again, it presses that window")
	expect(app.data["helped"].has("52") and not app.hint_btn.on, "and the house counts as helped")
	expect(Lights.count(_way()) == par - 1, "which was a step on a shortest way")
	# A press by hand ends the hint.
	app.on_hint()
	expect(app.ring >= 0 and app.ring_left == par - 1, "the next hint counts one fewer")
	var other := _idle_window()
	app.on_press(other)
	expect(app.ring == -1 and app.house_view.ring == -1, "a press ends the hint")
	app.on_hint()
	app.on_undo()
	expect(app.ring == -1, "so does undo")
	app.on_hint()
	app.on_again()
	expect(app.ring == -1, "and start again")
	# Asking only, and never letting it press, is no help.
	QaStage.stage(app, 52, 0)
	for _k in 40:
		if app.solved:
			break
		app.on_hint()
		app.on_press(app.ring)
	expect(app.solved and app.presses == par and app.last_grade == Save.FEWEST and app.data["helped"].is_empty(), "pressing the shown window yourself is done alone, in the fewest presses")
	# To the end with the hint.
	QaStage.stage(app, 52, 0)
	var asked := 0
	while not app.solved and asked < 100:
		app.on_hint()
		asked += 1
	expect(app.solved and app.presses == par and asked == 2 * par, "the hint alone finishes the house in %d presses (%d, asked %d times)" % [par, app.presses, asked])
	expect(app.last_grade == Save.HELPED and app.data["done"]["52"] == Save.HELPED, "done with help")
	expect(app.sentence.text == Words.GOODNIGHT_HELPED, "and it says so: %s" % app.sentence.text)
	expect(not app.data["helped"].has("52"), "the flag is put away once the house sleeps")
	app.on_hint()
	expect(app.ring == -1, "a sleeping house gives no hint")


## A press that no shortest way needs: the hint points back at it.
func astray() -> void:
	app.qa_mode("astray")
	expect(app.index == 40 and app.presses == 1 and Lights.count(app.pressed) == 1, "one press to no purpose")
	var w := _lowest(app.pressed)
	expect(app.ring == w and bool(app.pressed >> app.ring & 1), "the hint points back at the pressed window (%d, pressed %d)" % [app.ring, w])
	expect(app.sentence.text == Words.HINT_BACK, "and says that a shortest way takes it back: %s" % app.sentence.text)
	expect(app.ring_left == int(app.house["par"]) + 1, "one press more than the house needs is left (%d)" % app.ring_left)
	app.on_hint()
	expect(app.pressed == 0 and app.presses == 0 and app.lit == int(app.house["start"]), "asked again, it takes the press back, and its count too (%d)" % app.presses)
	expect(app.data["helped"].has("40"), "that was the hint's doing")
	# The player follows the advice alone: the press is taken back, not counted again, and the moon is still to be had.
	app.qa_mode("astray")
	var back: int = app.ring
	app.on_press(back)
	expect(app.pressed == 0 and app.presses == 0 and not app.data["helped"].has("40"), "pressing the shown window oneself takes the press back (%d presses)" % app.presses)
	_press_the_way()
	expect(app.solved and app.presses == int(app.house["par"]) and app.last_grade == Save.FEWEST, "and the house can still be done in the fewest")
	expect(app.sentence.text == Words.GOODNIGHT_FEWEST, "which it then says")
	# Without the hint pointing there, a second press on a pressed window is an ordinary press and counts.
	QaStage.stage(app, 40, 0)
	app.on_press(0)
	app.on_press(0)
	expect(app.pressed == 0 and app.presses == 2, "two presses on one window count as two")
	# Pointing back comes first, whatever else is on the way.
	QaStage.stage(app, 100, 0)
	var idle := _idle_window()
	app.on_press(idle)
	var way := _way()
	if way >> idle & 1:
		app.on_hint()
		expect(app.ring == idle, "a useless press is named before any other window")
	else:
		expect(Lights.count(way) <= int(app.house["par"]) + 1, "or another way is as short")


func three_ways_to_sleep() -> void:
	QaStage.stage(app, 52, 0)
	var par := int(app.house["par"])
	var before: int = app.data["finished"]
	var idle := _idle_window()
	app.on_press(idle)
	app.on_press(idle)
	_press_the_way()
	# The count goes on from the review request's own count when that is higher (a lost save), so compare from here.
	var finished: int = app.data["finished"] - 1
	expect(app.solved and app.presses == par + 2 and app.last_grade == Save.ALONE and app.data["done"]["52"] == Save.ALONE, "with two presses too many: done, not in the fewest")
	expect(app.sentence.text == Words.GOODNIGHT % [par + 2, par], "it says how many: %s" % app.sentence.text)
	expect(app.data["finished"] > before and app.review.completions() == app.data["finished"], "counted, also for the review request (%d)" % app.data["finished"])
	expect(app.house_view.buttons.all(func(b: Button) -> bool: return b.disabled) and app.next_btn.visible, "and the house sleeps")
	app.on_again()
	_press_the_way()
	expect(app.solved and app.presses == par and app.last_grade == Save.FEWEST and app.data["done"]["52"] == Save.FEWEST, "again in the fewest: the moon")
	expect(app.sentence.text == Words.GOODNIGHT_FEWEST and app.data["finished"] == finished + 2, "and it says so")
	app.on_again()
	for _k in 100:
		app.on_hint()
	expect(app.solved and app.last_grade == Save.HELPED and app.sentence.text == Words.GOODNIGHT_HELPED, "with the hint afterwards: it says the hint helped")
	expect(app.data["done"]["52"] == Save.FEWEST and app.data["finished"] == finished + 3 and app.data["helped"].is_empty(), "but the moon stays")
	# A press undone does not leave the help behind when the house is then done alone.
	QaStage.stage(app, 53, 0)
	app.on_hint()
	app.on_hint()
	app.on_undo()
	_press_the_way()
	expect(app.solved and app.last_grade == Save.FEWEST, "help that was undone does not count")
	# Help stays help however the rest is played.
	QaStage.stage(app, 54, 0)
	app.on_hint()
	app.on_hint()
	_press_the_way()
	expect(app.solved and app.last_grade == Save.HELPED and app.presses == int(app.house["par"]), "one window from the hint: done with help")


func along_the_row() -> void:
	QaStage.stage(app, 5, 99)
	expect(app.solved, "house 5 sleeps")
	app.data["done"] = {}
	for i in Houses.count():
		app.data["done"][str(i)] = Save.ALONE
	for i in [3, 8, 9]:
		app.data["done"].erase(str(i))
		app.data["boards"].erase(str(i))
	app.render()
	expect(app.next_house() == 8 and app.next_btn.text == "Next house", "the next house that is still lit, past the ones that sleep (%d)" % app.next_house())
	app.data["done"]["8"] = Save.HELPED
	app.data["done"]["9"] = Save.FEWEST
	expect(app.next_house() == 3, "after the last one, the one that was left out (%d)" % app.next_house())
	app.on_next()
	expect(app.index == 3 and not app.solved, "Next house opens it")
	QaStage.stage(app, 179, 99)
	app.data["done"] = {"179": Save.ALONE}
	expect(app.next_house() == 0, "after the last house of the row comes the first")
	for i in Houses.count():
		app.data["done"][str(i)] = Save.ALONE
	app.render()
	expect(app.next_house() == -1, "when every house sleeps there is no next one")
	expect(app.next_btn.text == "All houses" and app.next_btn.visible, "and the button leads to the row: %s" % app.next_btn.text)
	app.on_next()
	expect(app.pages.open_name == "HousesPage" and app.index == 179, "which opens")
	app.pages.close()
	# A quick second tap on Next house does not skip a house (only with animation; tests run without).
	QaStage.stage(app, 60, 99)
	app.instant = false
	app._guarded = Time.get_ticks_msec() + 10000
	app.on_next()
	expect(app.index == 60, "a second quick tap does not leave the finished house")
	app._guarded = 0
	var onward: int = app.next_house()
	app.on_next()
	expect(app.index == onward and onward > 60, "a slow one goes on (%d)" % app.index)
	app.instant = true
	app.on_next()
	expect(app.index == onward, "Next house does nothing while the house is awake")
	app.open_house(-5)
	expect(app.index == 0, "a house before the first is the first")
	app.open_house(999)
	expect(app.index == 179, "a house after the last is the last")


func coming_back() -> void:
	QaStage.stage(app, 40, 0)
	var a := _idle_window()
	app.on_press(a)
	app.on_press(a)
	app.on_press(a)
	app.open_house(100)
	expect(app.index == 100 and app.presses == 0 and app.past.is_empty(), "another house opens untouched")
	var b := _lowest(_way())
	app.on_press(b)
	app.persist()
	await _close()
	await _open()
	expect(app.index == 100 and app.pressed == 1 << b and app.presses == 1, "after a restart the same house with its pressed window")
	expect(app.lit == Lights.lights(app.house["front"], app.house["start"], app.pressed) and app.house_view.marks == app.pressed and _names_fit(), "lights, pots and words follow")
	expect(app.undo_btn.disabled and not app.again_btn.disabled, "undo starts afresh; start again is there")
	app.open_house(40)
	expect(app.pressed == 1 << a and app.presses == 3, "and the other house as it was left, with its three presses")
	var backup := Save.backup(app.data)
	QaStage.enter(app, "first")
	app.persist()
	expect(app.index == 0 and app.data["boards"].is_empty(), "a fresh start")
	expect(app.adopt_backup(backup) and app.index == 40 and app.pressed == 1 << a and app.presses == 3, "a backup brings it back")
	expect(not app.adopt_backup("not a backup") and app.index == 40, "other text changes nothing")
	await _close()
	await _open()
	expect(app.index == 40 and app.presses == 3 and app.data["boards"].has("100"), "the restored game was saved")
	# Leaving the app saves without a press.
	app.data["boards"].erase("20")  # as it first stood
	app.open_house(20)
	app.on_hint()
	app.on_hint()
	app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var on_disk := Save.read()
	expect(on_disk["house"] == 20 and on_disk["boards"].has("20") and on_disk["helped"].has("20"), "pausing the app saves the house and that it was helped")
	await _close()
	await _open()
	expect(app.index == 20 and app.presses == 1 and app.data["helped"].has("20"), "help is remembered over a restart")
	_press_the_way()
	expect(app.solved and app.last_grade == Save.HELPED, "so the house is done with help")


func asleep_when_reopened() -> void:
	QaStage.stage(app, 40, 0)
	_press_the_way()
	var par := int(app.house["par"])
	expect(app.solved and app.last_grade == Save.FEWEST, "house 40 done in the fewest presses")
	app.data["boards"].erase("41")  # as it first stood
	app.open_house(41)
	expect(not app.solved and app.house_view.moon == 0.0 and not app.next_btn.visible, "the next one is awake")
	app.open_house(40)
	expect(app.solved and app.lit == 0 and app.presses == par and app.last_grade == 0, "reopened, the finished house is asleep")
	expect(app.sentence.text == Words.GOODNIGHT_FEWEST, "and still says how it was done: %s" % app.sentence.text)
	expect(app.next_btn.visible and not app.undo_btn.visible and not app.hint_btn.visible and app.house_view.moon == 1.0, "with the moon and the way on")
	expect(app.house_view.buttons.all(func(b: Button) -> bool: return b.disabled) and _names_fit(), "and takes no presses")
	app.on_press(0)
	expect(app.solved and app.presses == par, "really none")
	await _close()
	await _open()
	expect(app.index == 40 and app.solved and app.next_btn.visible and app.sentence.text == Words.GOODNIGHT_FEWEST, "also after a restart")
	app.on_again()
	expect(not app.solved and app.presses == 0 and app.data["done"]["40"] == Save.FEWEST, "it can be played again, and stays done in the row")


## Done in the fewest, started again, done worse, left and found again: it must not say "nobody could do it in fewer".
func the_sentence_is_true_later() -> void:
	QaStage.stage(app, 40, 99)
	var par := int(app.house["par"])
	expect(app.solved and app.presses == par and app.sentence.text == Words.GOODNIGHT_FEWEST, "house 40 in the fewest")
	app.on_again()
	var idle := _idle_window()
	app.on_press(idle)
	app.on_press(idle)
	_press_the_way()
	expect(app.solved and app.presses == par + 2 and app.sentence.text == Words.GOODNIGHT % [par + 2, par], "done again with two presses too many: it says so")
	expect(int(app.data["done"]["40"]) == Save.FEWEST, "the moon once earned stays in the row")
	app.open_house(41)
	app.open_house(40)
	expect(app.solved and app.last_grade == 0 and app.sentence.text == Words.GOODNIGHT % [par + 2, par], "found again, it still counts the presses that are on the board: %s" % app.sentence.text)
	app.persist()
	await _close()
	await _open()
	expect(app.index == 40 and app.solved and app.sentence.text == Words.GOODNIGHT % [par + 2, par], "and after a restart too: %s" % app.sentence.text)
	# A house the hint finished says so once; found again, it only counts.
	QaStage.stage(app, 41, 0)
	while not app.solved:
		app.on_hint()
	expect(app.sentence.text == Words.GOODNIGHT_HELPED, "the hint's house says the hint helped")
	app.open_house(42)
	app.open_house(41)
	expect(app.sentence.text == Words.GOODNIGHT_FEWEST and app.presses == int(app.house["par"]), "found again, it says what is true of the presses on the board")


## The list of all houses shows a house as it stands now: started again and lit, it is awake.
func the_row_shows_today() -> void:
	QaStage.stage(app, 40, 99)
	app.on_again()
	app.on_press(0)
	app.open_house(41)
	app.pages.open_houses()
	var thumb = app.page_layer.find_child("House_40", true, false)
	expect(thumb != null and thumb.how == 0 and thumb.accessibility_name.ends_with(Words.standing(0)), "a house started again is drawn lit and read as lit")
	expect(thumb != null and thumb.lit == Lights.lights(Houses.all()[40]["front"], Houses.all()[40]["start"], 1), "with exactly the windows that are lit")
	# started again and not touched since: nothing is saved for it, and it must still be drawn as it stands
	app.pages.close()
	QaStage.stage(app, 40, 99)
	app.on_again()
	app.open_house(41)
	app.pages.open_houses()
	thumb = app.page_layer.find_child("House_40", true, false)
	expect(thumb != null and thumb.lit == Houses.all()[40]["start"] and thumb.how == 0 and thumb.accessibility_name.ends_with(Words.standing(0)), "a house started again and left alone is lit too")
	var head = app.page_layer.find_child("Street_1", true, false)
	var dark := 0
	for k in 30:
		dark += 1 if app.page_layer.find_child("House_%d" % (30 + k), true, false).lit == 0 else 0
	expect(head != null and head.text.ends_with(" %d / 30" % dark), "the count over a street is the number of dark houses in it (%d): %s" % [dark, head.text])
	var other = app.page_layer.find_child("House_5", true, false)
	expect(other != null and other.how == int(app.data["done"]["5"]), "a sleeping house keeps its mark")
	app.pages.close()


## The very first house, before anything is pressed, shows where to press; nowhere else and never again.
func the_first_frame() -> void:
	app.qa_mode("first")
	expect(app.ring == -1 and app.first_press() == 4 and app.house_view.ring == 4, "a frame on the middle window of the first house")
	expect(not Words.window(app, 4).contains(I18n.t("the hint points here")), "it is not called a hint")
	app.on_press(0)
	expect(app.first_press() == -1 and app.house_view.ring == -1, "gone after the first press")
	app.on_undo()
	expect(app.first_press() == 4, "back when the press is undone")
	app.open_house(1)
	expect(app.first_press() == -1, "not on the second house")
	QaStage.stage(app, 0, 0)
	expect(app.first_press() == -1, "and not for somebody who has put a house to sleep before")


func _mouse(canvas_at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = root.get_final_transform() * canvas_at
	e.global_position = e.position
	root.push_input(e)


func a_real_finger() -> void:
	QaStage.stage(app, 40, 0)
	for _k in 3:
		await process_frame
	var w := _idle_window()
	var at: Vector2 = app.house_view.buttons[w].get_global_rect().get_center()
	_mouse(at, true)
	expect(app.house_view.held == w and app.presses == 0, "a finger down outlines what the window would switch (%d)" % app.house_view.held)
	_mouse(at, false)
	expect(app.house_view.held == -1 and app.pressed == 1 << w and app.presses == 1, "let go, the window is pressed (%d)" % app.pressed)
	await process_frame
	var corner: Vector2 = app.house_view.buttons[w].get_global_rect().position + Vector2(2, 2)
	_mouse(corner, true)
	_mouse(corner, false)
	expect(app.pressed == 0 and app.presses == 2, "the whole square is the target, to its corner")
	await process_frame
	for pair in [[app.hint_btn, "hint"], [app.undo_btn, "undo"]]:
		var b: Button = pair[0]
		_mouse(b.get_global_rect().get_center(), true)
		_mouse(b.get_global_rect().get_center(), false)
		await process_frame
	expect(app.presses == 1 and app.ring == -1, "a finger on the hint and on undo works them (%d presses)" % app.presses)
	_mouse(app.sign_btn.get_global_rect().get_center(), true)
	_mouse(app.sign_btn.get_global_rect().get_center(), false)
	await process_frame
	expect(app.pages.open_name == "HousesPage", "a finger on the street sign opens the row")
	var left_as: Array = app.data["boards"]["40"].duplicate()
	for b in app.house_view.buttons.duplicate():
		if not app.pages.is_open():
			break
		# Where this window is, the page shows its name, its key or a house of the row; never the window.
		_mouse(b.get_global_rect().get_center(), true)
		_mouse(b.get_global_rect().get_center(), false)
	expect(app.data["boards"]["40"] == left_as and left_as[1] == 1, "a page over the house keeps fingers off its windows (%s)" % str(app.data["boards"]["40"]))
	app.pages.close()


## With animation: the rules do not wait, the moon comes out, and closing in the middle is safe.
func the_moon_rises() -> void:
	app.instant = false
	QaStage.stage(app, 0, 0)
	await process_frame
	app.on_press(4)
	expect(app.solved and app.data["done"].has("0") and app.next_btn.visible, "the rules do not wait for the picture")
	expect(app.house_view.moon < 1.0, "the moon is still on its way")
	await create_timer(1.3).timeout
	expect(app.house_view.moon == 1.0 and not app.house_view.is_processing(), "the moon is out and the picture has come to rest (%.2f)" % app.house_view.moon)
	app.on_again()
	await process_frame
	app.on_press(4)
	await process_frame
	await _close()
	await _open()
	app.instant = true
	expect(app.house_view.buttons.size() == 9 and app.solved and app.house_view.moon == 1.0, "closing while the moon rises is safe")
	app.motion.reduced_motion = true
	app.instant = false
	app.on_again()
	app.on_press(4)
	expect(app.house_view.moon == 1.0 and not app.house_view.is_processing(), "with Reduce motion everything changes at once")
	app.motion.reduced_motion = false
	app.instant = true


func random_moves() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	QaStage.stage(app, 100, 0)
	var ends := 0
	var hinted := 0
	for k in RANDOM_MOVES:
		var roll := rng.randf()
		if app.solved and k % 4 == 0:
			ends += 1
			app.on_next()
			app.pages.close()
		elif roll < 0.50:
			app.on_press(rng.randi_range(0, _n() - 1))
		elif roll < 0.62:
			app.on_undo()
		elif roll < 0.86:
			app.on_hint()
			hinted += 1
		elif roll < 0.90:
			app.on_again()
		elif roll < 0.93:
			app.qa_play_moves(2)
		elif roll < 0.96:
			app.open_house(rng.randi_range(0, Houses.count() - 1))
		else:
			app.on_press(rng.randi_range(-3, 70))
		var front: Dictionary = app.house["front"]
		expect(app.lit == Lights.lights(front, app.house["start"], app.pressed), "move %d: the lights are the start and the pressed windows" % k)
		expect(app.pressed >= 0 and app.pressed < 1 << _n(), "move %d: only windows are pressed" % k)
		expect(app.presses >= Lights.count(app.pressed) and (app.presses - Lights.count(app.pressed)) % 2 == 0, "move %d: %d presses fit %d pressed windows" % [k, app.presses, Lights.count(app.pressed)])
		expect(app.solved == (app.lit == 0), "move %d: the house sleeps exactly when it is dark" % k)
		expect(_names_fit(), "move %d: every window says what it is" % k)
		expect(app.solved == app.next_btn.visible and app.solved != app.undo_btn.visible and app.solved != app.hint_btn.visible, "move %d: the buttons fit" % k)
		expect(app.house_view.lit == app.lit and app.house_view.marks == app.pressed and app.house_view.ring == app.ring and app.house_view.solved == app.solved, "move %d: the picture shows the state" % k)
		expect(app.ring >= -1 and app.ring < _n() and (app.ring == -1 or not app.solved), "move %d: the hint points at a window or at nothing" % k)
		expect(not app.sentence.text.is_empty() and not app.sentence.text.contains("%"), "move %d: there is a whole sentence: %s" % [k, app.sentence.text])
		expect(not app.solved or app.data["done"].has(str(app.index)), "move %d: a dark house is marked as done" % k)
		var kept: Variant = app.data["boards"].get(str(app.index))
		expect(kept == ([app.pressed, app.presses] if app.presses > 0 else null), "move %d: what is saved is what is shown" % k)
		expect(app.undo_btn.disabled == app.past.is_empty() and app.again_btn.disabled == (app.presses == 0), "move %d: undo and start again are offered when they do something" % k)
	expect(ends > 2 and hinted > 100, "houses were done on the way (%d), hints were asked (%d)" % [ends, hinted])
	expect(Save.read() == Save.clean(app.data), "after %d moves the file holds the game" % RANDOM_MOVES)


func every_house_with_the_hint() -> void:
	var total := 0
	for i in Houses.count():
		QaStage.stage(app, i, 0)
		var par := int(app.house["par"])
		var asked := 0
		var counted := true
		while not app.solved and asked < 200:
			app.on_hint()
			asked += 1
			if asked % 2 == 1:
				counted = counted and app.ring >= 0 and app.ring_left == par - app.presses and not bool(app.pressed >> app.ring & 1)
		total += app.presses
		expect(app.solved and app.presses == par, "house %d is done by the hint alone in %d presses (%d)" % [i, par, app.presses])
		expect(asked == 2 * par and counted, "house %d: every hint named a new window and counted the presses left" % i)
		expect(app.data["done"][str(i)] == Save.HELPED and app.last_grade == Save.HELPED, "house %d is done with help" % i)
	print("the hint alone put all %d houses to sleep in %d presses" % [Houses.count(), total])
