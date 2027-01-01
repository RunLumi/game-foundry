extends Control
## Daily Fill-In: the state of the open paper and what the player does. Rules and reasons are in rules.gd, the papers in
## papers.gd; page_view.gd draws the page, word_list.gd the list, screen.gd builds and fit.gd sizes the screen, every
## sentence is in words.gd, the sheets in sheets.gd and the files it names. See ../DESIGN.md.

const Rules = preload("res://scripts/rules.gd")
const Papers = preload("res://scripts/papers.gd")
const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const Words = preload("res://scripts/words.gd")
const Sheets = preload("res://scripts/sheets.gd")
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

const RELEASE := 10  # the store build number; raise with every store release (review request limit)

var data: Dictionary = {}  # see save.gd
var paper: Dictionary = {}  # see rules.gd
var placed: Array = []  # the word in every place, or -1
var letters: Array = []
var chosen := 0  # the place under the marker
var length := 5  # the letters of the words in the list
var over := false
var numbers := false
var hint := {}  # the advice on the screen: kind, slot, word, level
var said := ""  # what words.gd says instead of the usual
var clash: Array = []  # [word, letter] of a word that did not fit
var history: Array = []  # steps back, see save.gd
var instant := false  # no waiting for animation (headless tests and captures)
var using_keys := false
var pal: Dictionary = {}
var f_name: Font
var f_title: Font
var f_letter: Font
var f_word: Font
var f_pen: Font
var f_digit: Font
var f_ui: Font
var f_ui_bold: Font
var motion := Motion.new()
var review := ReviewBridge.new()
var view
var list
var title: Label
var place: Label
var sentence: Label
var after: Label
var header_row: Control
var sentence_row: Control
var list_row: Control
var end_row: Control
var tool_row: Control
var scroll: ScrollContainer
var margin: MarginContainer
var page: VBoxContainer
var fx_layer: Control
var sheet_layer: Control
var papers_btn: Button
var help_btn: Button
var menu_btn: Button
var back_btn: Button
var on_btn: Button
var hint_btn: Button
var rubber_btn: Button
var undo_btn: Button
var fits_btn: Button
var next_btn: Button
var sheets: Sheets
var quit_app: Callable  # replaced by tests, so no test really quits
var _fitted := 0  # what the page was last laid out for, see _fit_page()
var _settling := 0  # frames in which it is laid out once more


func _ready() -> void:
	instant = DisplayServer.get_name() == "headless"
	motion.owner = self
	review.load_state()
	Display.watch(self)
	get_viewport().size_changed.connect(_resized)
	get_tree().quit_on_go_back = false  # Back closes a sheet first, see _notification
	quit_app = get_tree().quit
	var d := Save.read()
	_adopt(first_start() if d.is_empty() else d)


func _process(_delta: float) -> void:
	_fit_page()  # the window can settle to its real size after the page was built


# ── data ────────────────────────────────────────────────────────────────────
## The papers begin in the player's language, or with numbers when there are no words in it.
static func first_start(locale: String = "") -> Dictionary:
	var d := Save.defaults()
	var code := (I18n.device_locale() if locale == "" else locale).split("_")[0]
	d["set"] = code if Papers.is_set(code) else "num"
	d["open"] = Papers.book(d["set"], 5)[0]
	return d


## Takes over saved data (at launch, or from a restored backup) and shows its paper.
func _adopt(d: Dictionary) -> void:
	data = d
	motion.reduced_motion = bool(data["reduced_motion"])
	_enter()
	if not over and placed != Rules.blank(paper):
		said = "back"
	rebuild()


func persist() -> void:
	var id: String = paper["id"]
	data["open"] = id
	if history.is_empty():
		data["steps"].erase(id)
	else:
		data["steps"][id] = history
	if over or placed == Rules.blank(paper):
		data["pages"].erase(id)
	else:
		data["pages"][id] = placed.duplicate()
	data["reduced_motion"] = motion.reduced_motion
	Save.write(data)


## Replaces the saved data with a backup's, and shows its paper.
func adopt_backup(text: String) -> bool:
	var d := Save.restore(text)
	if d.is_empty():
		return false
	Save.apply_display(text)
	_adopt(d)
	persist()
	return true


## Lays the paper of the saved data on the table: as it was left, finished, or clean.
func _enter() -> void:
	var id: String = data["open"]
	paper = Papers.open(id)
	numbers = Papers.is_numbers(id)
	history = data["steps"].get(id, []).duplicate()
	over = data["done"].has(id) and not data["pages"].has(id) and history.is_empty()
	placed = paper["answer"].duplicate() if over else data["pages"].get(id, Rules.blank(paper)).duplicate()
	letters = Rules.letters(paper, placed)
	_quiet()
	_choose(_first_open(paper["start"]) if not over else 0)


func _quiet() -> void:
	hint = {}
	said = ""
	clash = []


# ── build ───────────────────────────────────────────────────────────────────
## Builds the whole screen again, for a new language or look. The paper stays as it is.
func rebuild() -> void:
	I18n.apply(str(data["lang"]))
	pal = Palette.tokens(str(data["look"]))
	Screen.clear(self)
	_fonts()
	sheets = Sheets.new(self)
	Screen.build(self)
	view.cell_tapped.connect(tap_cell)
	view.stepped.connect(step)
	list.word_pressed.connect(put)
	list.length_pressed.connect(choose_length)
	_fitted = 0
	SafeArea.attach(scroll)
	Display.apply(self)
	_show_paper()
	_fit_page()


func _fonts() -> void:
	f_name = Look.font("res://fonts/Fraunces-Variable.ttf", 760, {"opsz": 144, "SOFT": 30, "WONK": 1})
	f_letter = Look.font("res://fonts/Fraunces-Variable.ttf", 640, {"opsz": 36, "SOFT": 0})
	f_word = Look.font("res://fonts/Fraunces-Variable.ttf", 560, {"opsz": 24, "SOFT": 0})
	(f_word as FontVariation).spacing_glyph = 1
	f_pen = load("res://fonts/PatrickHand-Letters.ttf")
	f_digit = Look.font("res://fonts/AtkinsonHyperlegible-Bold.ttf", 700)
	# One family for a whole language: Atkinson where it has every letter, otherwise Commissioner, which also has
	# the rest of Latin, Greek and Cyrillic. Other scripts come from the bundled Chinese fonts or the device.
	var sample := I18n.translated_sample()
	var latin: Font = load("res://fonts/AtkinsonHyperlegible-Regular.ttf")
	if range(sample.length()).all(func(i: int) -> bool: return sample.unicode_at(i) <= 0x20 or latin.has_char(sample.unicode_at(i))):
		f_ui = Look.font("res://fonts/AtkinsonHyperlegible-Regular.ttf", 400)
		f_ui_bold = Look.font("res://fonts/AtkinsonHyperlegible-Bold.ttf", 700)
		f_title = Look.font("res://fonts/Fraunces-Variable.ttf", 700, {"opsz": 72, "SOFT": 20})
	else:
		f_ui = Look.font("res://fonts/Commissioner-Variable.ttf", 450)
		f_ui_bold = Look.font("res://fonts/Commissioner-Variable.ttf", 680)
		f_title = Look.font("res://fonts/Commissioner-Variable.ttf", 760)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title]):
		push_warning("No readable font for %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")


func _resized() -> void:
	_fit_page.call_deferred()


## Called every frame, because the window and the fonts settle late; works only when something changed.
func _fit_page() -> void:
	if scroll == null or margin == null or tool_row == null or end_row == null:
		return
	var now := hash([get_viewport_rect().size, scroll.offset_top, scroll.offset_bottom, scroll.offset_left, scroll.offset_right,
		Display.large_text, sentence.text, place.text, over, paper["id"], length, f_ui.fallbacks])
	if now != _fitted:
		_fitted = now
		_settling = 3
	if _settling > 0:
		_settling -= 1
		Fit.apply(self)


# ── choosing a place ────────────────────────────────────────────────────────
func _choose(slot: int) -> void:
	chosen = slot
	length = paper["slots"][slot].size()


## A tap on a square chooses its place; a second tap, or a tap where the other place is still open, the one that crosses.
func tap_cell(cell: int) -> void:
	if over:
		return
	var hits := range(paper["slots"].size()).filter(func(i: int) -> bool: return cell in paper["slots"][i])
	if hits.is_empty():
		return
	var pick: int = hits[0]
	if hits.size() == 2:
		if chosen in hits:
			pick = hits[1 - hits.find(chosen)]
		elif placed[hits[0]] >= 0 and placed[hits[1]] < 0:
			pick = hits[1]
	_quiet()
	_choose(pick)
	if data["coach"] == 1:
		data["coach"] = 2
		persist()
	Feedback.play("tap", self)
	render()


## The place before or after, in reading order.
func step(by: int) -> void:
	if over:
		return
	_quiet()
	_choose(posmod(chosen + by, placed.size()))
	render()


## A tab of the list: words of this length, and an open place for them.
func choose_length(n: int) -> void:
	if over:
		return
	_quiet()
	var size := placed.size()
	var found := -1
	for k in range(1, size + 1):
		var i := (chosen + k) % size
		if paper["slots"][i].size() == n and (found < 0 or (placed[found] >= 0 and placed[i] < 0)):
			found = i
	_choose(found)
	Feedback.play("tap", self)
	render()


## The next open place: one that crosses `from` if there is one, otherwise the next in reading order.
func _first_open(from: int) -> int:
	if from >= 0:
		for x in Rules.crossings(paper, from):
			if placed[x[0]] < 0:
				return x[0]
	for k in placed.size():
		var i := (maxi(from, 0) + k) % placed.size()
		if placed[i] < 0:
			return i
	return maxi(from, 0)


func fitting() -> Array:
	return Rules.fits(paper, placed, chosen)


func say_length(n: int) -> String:
	return Words.length(numbers, n)


# ── play ────────────────────────────────────────────────────────────────────
## A tap on a word writes it where the marker is. A used word shows where it stands.
func put(w: int) -> void:
	if over:
		return
	_quiet()
	if w in placed:
		_choose(placed.find(w))
		Feedback.play("tap", self)
		render()
		return
	if chosen == paper["start"]:
		said = "printed"
		Feedback.play("error", self)
		render()
		return
	var word: String = paper["words"][w]
	var around := Rules.around(paper, placed, chosen)
	if not Rules.agrees(word, around):
		for k in around.size():
			if around[k] != "" and around[k] != word[k]:
				said = "clash"
				clash = [word, around[k]]
				view.refuse(paper["slots"][chosen][k])
				break
		Feedback.play("error", self)
		render()
		return
	var before := placed.duplicate()
	placed[chosen] = w
	_remember(before)
	data["coach"] = mini(int(data["coach"]) + 1, Save.COACH_STEPS)
	var wrote: Array = paper["slots"][chosen]
	letters = Rules.letters(paper, placed)
	if Rules.complete(paper, placed):
		_finish(wrote)
		return
	_choose(_first_open(chosen))
	Feedback.play("place", self)
	persist()
	view.show_letters(letters, wrote)
	render()


func rub_out() -> void:
	if over or placed[chosen] < 0:
		return
	_quiet()
	if chosen == paper["start"]:
		said = "printed"
		Feedback.play("error", self)
	else:
		var before := placed.duplicate()
		placed[chosen] = -1
		_remember(before)
		letters = Rules.letters(paper, placed)
		Feedback.play("tap", self)
		persist()
	render()


## Keeps what the last change replaced.
func _remember(before: Array) -> void:
	var changes: Array = []
	for i in before.size():
		if before[i] != placed[i]:
			changes.append([i, before[i]])
	history.append([chosen, changes])
	if history.size() > Save.STEPS:
		history.pop_front()


func undo() -> void:
	if over or history.is_empty():
		return
	var last: Array = history.pop_back()
	var back := placed.duplicate()
	for change in last[1]:
		back[change[0]] = change[1]
	if Rules.letters(paper, back).is_empty():  # only from a save somebody has changed
		history = []
		persist()
		render()
		return
	placed = back
	letters = Rules.letters(paper, placed)
	_quiet()
	_choose(last[0])
	Feedback.play("tap", self)
	if Rules.complete(paper, placed):  # back to a finished paper that was begun again
		history = []
		over = true
		persist()
		_show_paper()
		return
	persist()
	render()


func toggle_fits() -> void:
	data["fits"] = not data["fits"]
	_quiet()
	Feedback.play("tap", self)
	persist()
	if data["fits"] and placed[chosen] < 0 and fitting().is_empty():
		said = "none"
	render()


func can_begin_again() -> bool:
	return over or placed != Rules.blank(paper)


func begin_again() -> void:
	if not can_begin_again():
		return
	var before := placed.duplicate()
	over = false
	placed = Rules.blank(paper)
	_remember(before)
	letters = Rules.letters(paper, placed)
	_quiet()
	said = "cleared"
	_choose(_first_open(paper["start"]))
	persist()
	_show_paper()


## First where to look and why, then which word. The player still writes it.
func on_hint() -> void:
	if over:
		return
	var level := 0
	if not hint.is_empty():
		level = 1
	else:
		hint = Rules.advice(paper, placed, chosen)
	hint["level"] = level
	said = ""
	_choose(hint["slot"])
	data["helped"][paper["id"]] = true
	if data["coach"] == 2:
		data["coach"] = 3
	Feedback.play("tap", self)
	persist()
	render()


func _finish(wrote: Array) -> void:
	var id: String = paper["id"]
	over = true
	history = []
	data["done"][id] = maxi(1 if data["helped"].has(id) else 2, int(data["done"].get(id, 0)))
	data["helped"].erase(id)
	data["when"][id] = Papers.today()
	data["finished"] = maxi(int(data["finished"]), review.completions()) + 1  # goes on when the save was lost
	review.record_completion(int(data["finished"]))
	Feedback.play("solve", self)
	persist()
	view.show_letters(letters, wrote)
	view.finish(Words.day_name(Papers.today()), true)
	render()
	next_btn.grab_focus(not using_keys)


## After a daily paper: today's, then the last one not finished. In a book: the next one not finished, then the next size.
func next_id() -> String:
	var a := Papers.about(paper["id"])
	var todo := func(id: String) -> bool: return id != paper["id"] and not data["done"].has(id)
	if a["day"] > 0:
		for id in Papers.recent(a["set"], Papers.today(), 60):
			if todo.call(id):
				return id
	for size in Papers.SIZES:
		if size < a["size"]:
			continue
		var all := Papers.book(a["set"], size)
		var from := all.find(paper["id"])
		for k in all.size():
			var id: String = all[(from + 1 + k) % all.size()]
			if todo.call(id):
				return id
	return ""


func next_paper() -> void:
	at_rest()
	var id := next_id()
	if id == "":
		sheets.open_papers()
	else:
		open_paper(id)


## Lays another paper on the table. The one that lies there stays as it is for the next time.
func open_paper(id: String) -> void:
	persist()
	data["open"] = id
	data["set"] = Papers.about(id)["set"]
	_enter()
	persist()
	Feedback.play("page", self)
	_show_paper()
	motion.slide_swap(view, 1)


## A paper is finished and the player goes on: the one pause where the system review request may appear.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, over)


## sheets.gd calls this before it opens.
func let_go() -> void:
	said = ""


# ── render ──────────────────────────────────────────────────────────────────
func _show_paper() -> void:
	view.still = instant or motion.reduced_motion
	view.show_paper(paper, numbers)
	if over:
		view.finish(Words.day_name(data["when"][paper["id"]]) if data["when"].has(paper["id"]) else "", false)
	render()


func render() -> void:
	if view == null or not is_inside_tree():
		return
	place.text = Words.title(self)
	sentence.text = Words.sentence(self)
	view.still = instant or motion.reduced_motion
	view.chosen = [] if over else paper["slots"][chosen]
	view.circled = paper["slots"][hint["slot"]] if not hint.is_empty() and not over else []
	view.show_letters(letters)
	view.accessibility_name = sentence.text if over else Words.spoken(self)
	list_row.visible = not over
	end_row.visible = over
	if over:
		after.text = Words.after(self)
	else:
		list.show_list()
	var today := Papers.of_day(data["set"], Papers.today())
	papers_btn.fresh = today != "" and not data["done"].has(today) and today != paper["id"]
	papers_btn.accessibility_name = I18n.t("All papers") + (", " + I18n.t("Today's paper") if papers_btn.fresh else "")
	papers_btn.queue_redraw()
	for b in [back_btn, on_btn]:
		b.visible = not over
	for b in [hint_btn, fits_btn]:
		b.disabled = over
	rubber_btn.disabled = over or placed[chosen] < 0 or chosen == paper["start"]
	undo_btn.disabled = over or history.is_empty()
	hint_btn.on = not hint.is_empty()
	fits_btn.on = data["fits"]
	fits_btn.accessibility_name = I18n.t("%s, selected") % I18n.t("Only words that fit") if data["fits"] else I18n.t("Only words that fit")
	for b in [hint_btn, fits_btn, rubber_btn, undo_btn]:
		b.queue_redraw()
	_fitted = 0
	_fit_page()


func _input(e: InputEvent) -> void:
	if e is InputEventKey:
		using_keys = true
	elif e is InputEventMouseButton or e is InputEventScreenTouch:
		using_keys = false


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			if not is_node_ready() or data.is_empty():
				return
			if data["look"] == "auto" and pal != Palette.tokens("auto") and sheet_layer.get_child_count() == 0:
				rebuild()
			else:
				render()  # midnight may have passed
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Android's Back closes the sheet on top first, then saves and leaves.
			if is_node_ready() and not sheets.back():
				persist()
				quit_app.call()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			if is_node_ready() and not paper.is_empty():
				persist()


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ──────
func qa_reset(seed_value: int) -> void:
	QaStage.reset(self, seed_value)


func qa_play_moves(n: int) -> void:
	QaStage.play(self, n)


func qa_mode(what: String) -> void:
	QaStage.enter(self, what)
