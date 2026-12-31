extends Control
## Whimwood: the game's state and flow. The saw is cut.gd, the drawers' order sorting.gd, the pictures
## gallery.gd; board.gd, drawer.gd and hand.gd draw; screen.gd builds the screen, fit.gd sizes it, every
## sentence is in words.gd and the sheets in sheets.gd. See ../DESIGN.md.

const Cut = preload("res://scripts/cut.gd")
const Sorting = preload("res://scripts/sorting.gd")
const Gallery = preload("res://scripts/gallery.gd")
const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const Words = preload("res://scripts/words.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Screen = preload("res://scripts/screen.gd")
const Fit = preload("res://scripts/fit.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const I18n = preload("res://scripts/i18n.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const Look = preload("res://scripts/kit/skin.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const RELEASE := 1  # the store build number; raise with every store release (review request limit)
const NEAR := 0.42  # how far from home a dropped piece may be, in cells
const FIRST_SEED := 4
const FIRST_LOOSE := [6, 9, 10, 13, 14, 20, 21, 22]  # the first launch is nearly finished: eight are left

var data: Dictionary = {}  # see save.gd
var seed_no := 0
var drawer_of: Array = []  # piece number -> drawer
var here := 0  # the open drawer
var chosen := -1
var moved := false  # a piece has been set since the start
var said := ""  # what just happened, a word for words.gd
var instant := false  # no waiting for animation (headless tests and captures)
var using_keys := false
var pal: Dictionary = {}
var f_title: Font
var f_ui: Font
var f_ui_bold: Font
var motion := Motion.new()
var review := ReviewBridge.new()
var nudges := Nudges.new()
var board
var drawer
var hand
var tabs: Array = []
var sentence: Label
var header_row: Control
var sentence_row: Control
var tab_row: Control
var drawer_row: Control
var action_row: Control
var scroll: ScrollContainer
var margin: MarginContainer
var page: VBoxContainer
var fx_layer: Control
var sheet_layer: Control
var title_label: Label
var help_btn: Button
var menu_btn: Button
var hint_btn: Button
var picture_btn: Button
var shelf_btn: Button
var next_btn: Button
var sheets: Sheets
var quit_app: Callable  # replaced by tests, so no test really quits
var _was_chosen := false  # the lifted piece was chosen before
var _fitted := 0  # what the page was last laid out for, see _fit_page()
var _settling := 0  # frames in which it is laid out once more
var _cut: Dictionary = {}
var _placed := {}  # piece number -> true
var _tex: Texture2D


func _ready() -> void:
	instant = DisplayServer.get_name() == "headless"
	motion.owner = self
	review.load_state()
	Display.watch(self)
	get_viewport().size_changed.connect(_resized)
	get_tree().quit_on_go_back = false  # Back closes a sheet first, see _notification
	quit_app = get_tree().quit
	_adopt(Save.read())


func _process(delta: float) -> void:
	_fit_page()  # the window can settle to its real size after the page was built
	if board != null and board.glow > 0.0:
		board.glow = maxf(0.0, board.glow - delta / 2.4)
		board.queue_redraw()


# ── data ────────────────────────────────────────────────────────────────────
## Takes over saved data (at launch, or from a restored backup) and shows its picture.
func _adopt(d: Dictionary) -> void:
	data = d
	motion.reduced_motion = bool(data["reduced_motion"])
	if not data["begun"]:
		data["picture"] = Gallery.PICTURES[0]["id"]
		data["size"] = "small"
		data["open"][key()] = {"seed": FIRST_SEED, "set": range(Cut.count("small")).filter(func(i: int) -> bool: return not i in FIRST_LOOSE)}
	_lay_out()
	rebuild()


func persist() -> void:
	data["rest"] = seed_no if is_done() else -1
	if is_done():
		(data["open"] as Dictionary).erase(key())
	else:
		data["open"][key()] = {"seed": seed_no, "set": _placed.keys()}
	data["reduced_motion"] = motion.reduced_motion
	Save.write(data)


## Replaces the saved data with a backup's, and shows its picture.
func adopt_backup(text: String) -> bool:
	var d := Save.restore(text)
	if d.is_empty():
		return false
	Save.apply_display(text)
	_adopt(d)
	persist()
	return true


func index() -> int:
	return Gallery.index_of(data["picture"])


func key(picture: int = index(), size_name: String = data["size"]) -> String:
	return Gallery.PICTURES[picture]["id"] + "/" + size_name


func is_done() -> bool:
	return _placed.size() == (_cut["pieces"] as Array).size()


## Nothing has been finished yet: say how to play.
func is_first() -> bool:
	return int(data["finished"]) == 0


func times_done(picture: int, size_name: String) -> int:
	return int((data["done"] as Dictionary).get(key(picture, size_name), 0))


# ── build ───────────────────────────────────────────────────────────────────
## Builds the whole screen again, for a new language or look. The picture stays as it is.
func rebuild() -> void:
	I18n.apply(str(data["lang"]))
	pal = Palette.tokens(str(data["look"]))
	_drop_children()
	_fonts()
	sheets = Sheets.new(self)
	Screen.build(self)
	_fitted = 0
	SafeArea.attach(scroll)
	Display.apply(self)
	_fit_page()
	_dress()
	render()


func _drop_children() -> void:
	var gone: Array[Node] = []
	for c in get_children():
		if c.name != "FeedbackAudio":
			gone.append(c)
	# safe_area.gd binds viewport signals to controls and those connections outlive them.
	var resized_signal := get_viewport().size_changed
	for conn in resized_signal.get_connections():
		var cb: Callable = conn["callable"]
		for arg in cb.get_bound_arguments():
			if typeof(arg) != TYPE_OBJECT:
				continue
			if not is_instance_valid(arg) or (arg is Node and gone.any(func(g: Node) -> bool: return g == arg or g.is_ancestor_of(arg))):
				resized_signal.disconnect(cb)
				break
	for c in gone:
		remove_child(c)
		c.queue_free()


func _fonts() -> void:
	# A word must come from one font. Young Serif has only Latin letters; Greek and Cyrillic titles are Vollkorn.
	var other := TranslationServer.get_locale().get_slice("_", 0) in ["el", "bg", "ru", "uk"]
	f_title = Look.font("res://fonts/Vollkorn-Titles.ttf", 700) if other else Look.font("res://fonts/YoungSerif-Regular.ttf", 400)
	f_ui = Look.font("res://fonts/Commissioner-Variable.ttf", 500)
	f_ui_bold = Look.font("res://fonts/Commissioner-Variable.ttf", 700)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title]):
		push_warning("No readable font for %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")


func _resized() -> void:
	_fit_page.call_deferred()
	render()


## Called every frame, because the window and the fonts settle late; works only when something changed.
func _fit_page() -> void:
	if scroll == null or margin == null or next_btn == null:
		return
	var now := hash([get_viewport_rect().size, scroll.offset_top, scroll.offset_bottom, scroll.offset_left, scroll.offset_right,
		Display.large_text, title_label.text, sentence.text, hint_btn.text, picture_btn.text, shelf_btn.text, next_btn.text, drawer_row.visible,
		f_title.fallbacks, f_ui.fallbacks])  # the language list changes them, and with them how wide a text is
	if now != _fitted:
		_fitted = now
		_settling = 3
	if _settling > 0:
		_settling -= 1
		Fit.apply(self)


# ── a picture ───────────────────────────────────────────────────────────────
## Opens a picture where it was left. `fresh` saws it again.
func open_picture(i: int, size_name: String, fresh: bool = false) -> void:
	persist()
	data["picture"] = Gallery.PICTURES[clampi(i, 0, Gallery.count() - 1)]["id"]
	data["size"] = size_name
	data["begun"] = true
	data["rest"] = -1
	if fresh:
		(data["open"] as Dictionary).erase(key())
	_lay_out()
	persist()
	Feedback.play("page", self)
	_dress()
	render()


func _lay_out() -> void:
	var open: Dictionary = (data["open"] as Dictionary).get(key(), {})
	# A new cut every time: the seed moves on with each finished picture and with each start.
	seed_no = int(open["seed"]) if not open.is_empty() else int(hash([key(), data["finished"], Time.get_unix_time_from_system()]) % 1000000000)
	_cut = Cut.make(data["size"], Gallery.PICTURES[index()]["shapes"], seed_no)
	_placed = {}
	for i in open.get("set", []):
		_placed[int(i)] = true
	_tex = Gallery.picture(index())
	if open.is_empty() and int(data["rest"]) >= 0:  # finished, and not left yet: it is still on the table
		seed_no = int(data["rest"])
		_cut = Cut.make(data["size"], Gallery.PICTURES[index()]["shapes"], seed_no)
		for i in _cut["pieces"].size():
			_placed[i] = true
	drawer_of = Sorting.drawers(_cut["pieces"], _small())
	chosen = -1
	said = ""
	here = 1 if is_first() else 0
	if not loose(here).size():
		here = _next_drawer()


## A small readable copy of the picture, to sort the pieces by.
func _small() -> Image:
	var img := Gallery.thumb(index()).get_image()
	if img.is_compressed():
		img.decompress()
	img.resize(75, 100, Image.INTERPOLATE_BILINEAR)
	return img


## The loose pieces of a drawer, mixed.
func loose(n: int) -> Array:
	return Sorting.mixed(range(drawer_of.size()).filter(func(i: int) -> bool: return drawer_of[i] == n and not _placed.has(i)), seed_no)


func _next_drawer() -> int:
	for k in Sorting.DRAWERS:
		var n := (here + k) % Sorting.DRAWERS
		if not loose(n).is_empty():
			return n
	return here


## Gives the views what only changes with the picture, the language or the look.
func _dress() -> void:
	for v in [board, drawer]:
		v.pieces = _cut["pieces"]
		v.tex = _tex
	hand.tex = _tex
	hand.leave()
	drawer.gone = -1
	board.is_set = _placed
	board.glow = 0.0
	board.peek = false
	board.marked = -1
	drawer.fill(loose(here))
	board.queue_redraw()


# ── play ────────────────────────────────────────────────────────────────────
func open_drawer(n: int) -> void:
	if is_done():
		return
	var same := n == here and not loose(n).is_empty()
	_put_down()
	here = n
	said = "drawer" if loose(n).is_empty() else ""
	Feedback.play("page", self)
	drawer.fill(loose(n), same)
	render()


## No piece chosen, no place marked, nothing in the hand.
func _put_down() -> void:
	chosen = -1
	board.marked = -1
	board.peek = false
	drawer.gone = -1
	hand.leave()


func on_pick(id: int) -> void:
	if id == board.marked:
		return  # the marked piece is in the hand already; its place stays marked
	var same := id == chosen
	_put_down()
	said = ""
	if not same:
		chosen = id
		Feedback.play("tap", self)
	board.queue_redraw()
	render()


func on_lift(id: int, at: Vector2) -> void:
	var mark: int = board.marked if id == board.marked else -1
	_was_chosen = id == chosen and mark < 0
	_put_down()
	board.marked = mark
	chosen = id
	said = ""
	drawer.gone = id
	hand.take(_cut["pieces"][id], at)
	Feedback.play("tap", self)
	board.queue_redraw()
	render()


## A slow tap: the piece never left its spot. It counts as a tap, and the drawer does not move.
func on_put_back(id: int) -> void:
	drawer.gone = -1
	hand.leave()
	if _was_chosen:
		chosen = -1
	elif id >= 0:
		chosen = id
	render()


func on_drop(at: Vector2) -> void:
	var id := chosen
	if id < 0 or drawer.gone != id:
		return
	var p: Vector2 = board.to_units(at + hand.ABOVE - board.global_position)
	var piece: Dictionary = _cut["pieces"][id]
	drawer.gone = -1
	hand.leave()
	if p.distance_to(piece["home"]) <= NEAR * minf(_cut["cell"].x, _cut["cell"].y) + 6.0:
		set_piece(id)
	else:
		_back(Rect2(0, 0, Cut.W, Cut.H).has_point(p))


## A tap on the board: the chosen piece goes there, if it belongs there.
func on_board(at: Vector2) -> void:
	if is_done():
		return
	if board.peek:
		on_picture()
		return
	if chosen < 0:
		said = "nothing"
		render()
		return
	var piece: Dictionary = _cut["pieces"][chosen]
	if Geometry2D.is_point_in_polygon(at, piece["poly"]) or at.distance_to(piece["home"]) < NEAR * minf(_cut["cell"].x, _cut["cell"].y):
		set_piece(chosen)
	else:
		_back(true)


## The piece does not belong there. It lies in its drawer again and stays chosen after a tap or a drop.
func _back(tried: bool) -> void:
	said = "wrong" if tried else ""
	if tried:
		Feedback.play("error", self)
		drawer.show_piece(chosen)
	render()


func set_piece(id: int) -> void:
	if id < 0 or _placed.has(id):
		return
	_placed[id] = true
	moved = true
	data["begun"] = true
	_put_down()
	said = "figure" if _cut["pieces"][id]["figure"] != "" else ""
	Feedback.play("place", self)
	if is_done():
		_finish()
		return
	if loose(here).is_empty():
		here = _next_drawer()
		drawer.fill(loose(here))
	else:
		drawer.fill(loose(here), true)
	persist()
	board.queue_redraw()
	render()


func _finish() -> void:
	said = ""
	var k := key()
	data["done"][k] = int((data["done"] as Dictionary).get(k, 0)) + 1
	data["finished"] = int(data["finished"]) + 1
	review.record_completion(int(data["finished"]))
	persist()
	drawer.fill([])
	Feedback.play("solve", self)
	if not motion.reduced_motion and not instant:
		board.glow = 1.0
	board.queue_redraw()
	_fit_page()
	motion.celebrate(fx_layer, board.get_global_rect().get_center(), [pal["brass"], pal["leaf"], pal["bed"], pal["halo"]])
	render()


# ── buttons ─────────────────────────────────────────────────────────────────
## The first press marks the place of the chosen piece (or of the first one in the drawer), the second
## sets it. After the last piece this button saws the same picture again.
func on_hint() -> void:
	if is_done():
		at_rest()
		open_picture(index(), data["size"], true)
		return
	board.peek = false
	if board.marked >= 0:
		var id: int = board.marked
		set_piece(id)
		if not is_done():
			said = "hint_set"
			render()
		return
	if chosen < 0:
		if loose(here).is_empty():
			here = _next_drawer()
			drawer.fill(loose(here))
		chosen = loose(here)[0]
	board.marked = chosen
	drawer.show_piece(chosen)
	said = "hint"
	Feedback.play("tap", self)
	board.queue_redraw()
	render()


func on_picture() -> void:
	if not has_lid():
		return
	board.peek = not board.peek
	board.queue_redraw()
	render()


## Is there a picture to look at? With "title only" there is none until the last piece is in.
func has_lid() -> bool:
	return bool(data["lid"]) and not is_done()


func on_next() -> void:
	at_rest()
	open_picture(next_picture(), data["size"])


## The first picture after this one that has not been finished at this size, going round.
func next_picture() -> int:
	for k in range(1, Gallery.count()):
		var i := (index() + k) % Gallery.count()
		if times_done(i, data["size"]) == 0:
			return i
	return (index() + 1) % Gallery.count()


## A setting changed: it counts at once.
func settings_changed() -> void:
	persist()
	if not has_lid():
		board.peek = false
	board.queue_redraw()
	render()


## A picture is finished and the player goes on: the one pause where the system review request may appear.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, is_done())


# ── render ──────────────────────────────────────────────────────────────────
func render() -> void:
	if board == null or not is_inside_tree():
		return
	var done := is_done()
	title_label.text = Words.title(self)
	sentence.text = Words.sentence(self)
	sentence.accessibility_name = sentence.text
	board.under = "lines" if data["under"] == "faint" and not data["lid"] else data["under"]  # "title only" shows no picture
	board.queue_redraw()
	board.accessibility_name = Words.progress(self)
	drawer.chosen = chosen
	drawer.queue_redraw()
	tab_row.visible = not done  # the cabinet is empty: the picture takes its room
	drawer_row.visible = not done
	for i in tabs.size():
		_show_tab(i, done)
	_label(hint_btn, I18n.t("New cut") if done else I18n.t("Hint"))
	_label(picture_btn, I18n.t("Picture"))
	picture_btn.visible = not done
	picture_btn.disabled = not has_lid()
	Screen.dress(self, picture_btn, board.peek)
	_label(shelf_btn, I18n.t("Shelf"))
	next_btn.visible = done
	_label(next_btn, I18n.t("Next picture"))
	Screen.dress(self, next_btn, true)
	_fit_page()


func _show_tab(i: int, done: bool) -> void:
	var t: Button = tabs[i]
	var left := loose(i).size()
	var open := i == here and not done
	Screen.dress(self, t, open)
	t.show_as(left, open, f_ui_bold, Fit.shown(17))
	t.accessibility_name = "%s: %d" % [I18n.t(Screen.TAB_NAMES[i]), left]


func _label(b: Button, text: String) -> void:
	b.text = text
	b.accessibility_name = text


func _input(e: InputEvent) -> void:
	if e is InputEventKey:
		using_keys = true
	elif e is InputEventMouseButton or e is InputEventScreenTouch:
		using_keys = false


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			nudges.scheduler.set_in_session(true)
			if is_node_ready() and data.get("look") == "auto" and pal != Palette.tokens("auto") and sheet_layer.get_child_count() == 0:
				rebuild()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Android's Back closes the sheet on top first, then saves and leaves.
			if is_node_ready() and not sheets.back():
				persist()
				quit_app.call()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			nudges.scheduler.set_in_session(false)
			if is_node_ready() and drawer != null:
				drawer.let_go()
				persist()
				if what == NOTIFICATION_APPLICATION_PAUSED and Nudges.available():
					nudges.offer(not is_done() and _placed.size() > 0, Words.title(self), int(data["finished"]), ReviewBridge.local_day_ordinal() + 2)


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ──────
func qa_reset(seed_value: int) -> void:
	QaStage.reset(self, seed_value)


func qa_play_moves(n: int) -> void:
	QaStage.play(self, n)


func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
