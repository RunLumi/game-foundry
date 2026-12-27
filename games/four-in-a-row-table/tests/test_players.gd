extends SceneTree
## Names, disc colors, the next-level offer, Android Back, the links and Expert on its thread,
## all on the real scene.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Disc = preload("res://scripts/disc.gd")
const Display = preload("res://scripts/kit/display.gd")
const Fallbacks = preload("res://scripts/font_fallbacks.gd")
const I18n = preload("res://scripts/i18n.gd")
const SaveFile = preload("res://scripts/save_file.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _done(label: String) -> void:
	print("%s: %d checks, %d failures" % [label, checks, failures])
	quit(1 if failures > 0 else 0)


func _clean() -> void:
	for p in ["user://four_in_a_row_v1.json", "user://four_in_a_row_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _fresh() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	return scene


func _initialize() -> void:
	create_timer(100.0).timeout.connect(func() -> void:
		push_error("FAIL: watchdog")
		quit(1))
	call_deferred("_run")


func _lum(c: Color) -> float:
	var f := func(v: float) -> float:
		return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)


func _ratio(a: Color, b: Color) -> float:
	var x := _lum(a)
	var y := _lum(b)
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)


func _run() -> void:
	_clean()
	root.size = Vector2i(375, 667)
	# Colors: every choice stands out from the hole, and its marks from the disc.
	for i in 4:
		for back in [Disc.HOLE, Color("#0E3B43"), Color("#072228")]:
			expect(_ratio(Disc.SOLID[i][0], back) >= 3.0, "%s stands out from the board (%.1f)" % [Disc.SOLID_NAMES[i], _ratio(Disc.SOLID[i][0], back)])
			expect(_ratio(Disc.RINGED[i][0], back) >= 3.0, "%s stands out from the board" % Disc.RINGED_NAMES[i])
		expect(_ratio(Disc.RINGED[i][0], Disc.TEAL) >= 4.5, "the ring reads on %s" % Disc.RINGED_NAMES[i])
		for j in 4:
			expect(_ratio(Disc.SOLID[i][0], Disc.RINGED[j][0]) >= 1.5, "%s and %s differ in lightness" % [Disc.SOLID_NAMES[i], Disc.RINGED_NAMES[j]])
	var s := _fresh()
	await _settle(5)
	expect(s.level == 0, "a new player starts at Easy")
	s.coach_step = s.COACH.size()
	s.set_opponent("two", 0)
	s.sheets.open_menu()
	(s.find_child("PlayersButton", true, false) as Button).pressed.emit()
	await _settle()
	var e := s.find_child("Name1", true, false) as LineEdit
	e.text = "  Rosa  "
	e.text_changed.emit(e.text)
	expect(s.names[0] == "Rosa" and s.seat_names[0].text == "Rosa" and s.status.text == "Rosa: tap a column.", "a name is used at once: %s" % s.status.text)
	expect(e.get_global_rect().end.y < 667.0 * 0.5, "the name fields stay in the upper half, above a keyboard (%d)" % e.get_global_rect().end.y)
	var e2 := s.find_child("Name2", true, false) as LineEdit
	expect(e2.get_global_rect().end.y < 667.0 * 0.56, "the second one too (%d)" % e2.get_global_rect().end.y)
	for who in [1, 2]:
		var row := s.find_child("Colors%d" % who, true, false)
		expect(row.get_child_count() == 4, "four colors each")
		for b in row.get_children():
			expect((b as Control).size.x >= 44.0 and (b as Control).size.y >= 44.0 and (b as Control).accessibility_name != "", "a color button is large and has a name")
	(s.find_child("Colors1", true, false).get_child(2) as Button).pressed.emit()
	await _settle()
	expect(Disc.skin == [2, 0] and s.sheets.page == "players", "blue is chosen and the sheet stays open")
	(s.find_child("DoneButton", true, false) as Button).pressed.emit()
	await _settle()
	for c in [0, 1, 0, 1, 0, 1, 0]:
		s.tap_column(c)
	expect(s.status.text == "Rosa wins with four in a row.", "the winner is named: %s" % s.status.text)
	s.queue_free()
	await _settle()
	Disc.skin = [0, 0]
	s = _fresh()
	await _settle(5)
	expect(s.names == ["Rosa", ""] and Disc.skin == [2, 0], "names and colors are kept")
	Disc.skin = [0, 0]
	expect(SaveFile.clean_name("a\n\tb\u202Ecdefghijklmnopq") == "abcdefghijkl" and SaveFile.clean_name(5) == "", "names are cleaned and cut")
	expect(SaveFile.clean_name("%d %s") == "%d %s", "a percent sign is just text")
	s.names = ["%d %s", ""]
	s.set_opponent("two", 0)
	s.start_game(1)
	s.render()
	expect(s.status.text == "%d %s: tap a column.", "a name with a percent sign breaks nothing: %s" % s.status.text)

	# The next level is offered after two wins or two losses in a row.
	s.set_opponent("cpu", 0)
	s.streak = 1
	expect(s.offered_level() == -1, "one win offers nothing")
	s.qa_mode("win")
	await _settle(4)
	expect(s.streak == 2, "two wins in a row")
	var offer := s.find_child("OfferButton", true, false) as Button
	expect(offer != null and offer.text == "Harder: Steady", "the step up is offered")
	offer.pressed.emit()
	await _settle()
	expect(s.level == AI.STEADY and s.streak == 0 and not s.st["over"], "it starts a game at that level")
	s.streak = -2
	expect(AI.LEVEL_NAMES[s.offered_level()] == "Easy", "two losses offer the step down")
	s.set_opponent("cpu", AI.GENTLE)
	s.streak = -5
	expect(s.offered_level() == -1, "nothing below Gentle")
	s.set_opponent("cpu", AI.EXPERT)
	s.streak = 5
	expect(s.offered_level() == -1, "nothing above Expert")

	# Undo takes a win back from the record it went to, even after a change of level or players.
	s.set_opponent("cpu", 0)
	s.level_wins = [0, 0, 0, 0, 0, 0]
	s.games_played = 0
	s.games_won = 0
	s.qa_mode("win")
	await _settle()
	s.sheets.close_sheets()
	s.set_opponent("cpu", 2)
	s.undo()
	expect(s.level_wins == [0, 0, 0, 0, 0, 0] and s.games_won == 0 and s.games_played == 0, "the win leaves Easy, not Hard: %s" % str(s.level_wins))
	s.qa_mode("win")
	await _settle()
	s.set_opponent("two", 2)
	s.new_game()
	for c in [0, 1, 0, 1, 0, 1, 0] if s.st["turn"] == 1 else [1, 0, 1, 0, 1, 0, 1]:
		s.tap_column(c)
	expect(s.st["over"] and s.games_won == 1, "a finished game between two people")
	s.set_opponent("cpu", 2)
	s.undo()
	expect(s.games_won == 1 and s.games_played == 1 and s.level_wins[2] == 1, "undoing it leaves the record against the computer alone")
	s.sheets.close_sheets()

	# A hint stays lit when the screen is rebuilt.
	s.qa_mode("mid")
	s.relocalize()
	expect(s.hint_col >= 0 and s.board.hint_col == s.hint_col and s.status.text == "Try the lit column.", "the hinted column is still lit after a color change")

	# Larger text: every sheet keeps inside a small phone in every language, and all switches are translated.
	Display.set_large_text(true)
	var skipped: Array = []
	for code in I18n.LANGS:
		s.set_language(code)
		s.relocalize()
		if OS.get_name() == "Linux" and not Fallbacks.renders(s.f_ui, Fallbacks.translated_sample()):
			skipped.append(code)  # no font for it on the CI image: placeholder boxes have no real width
			continue
		for open in [s.sheets.open_menu, s.sheets.open_help, s.sheets.more.open_puzzles, s.sheets.more.open_players]:
			open.call()
			Display.apply(s)
			await _settle(2)
			var edge := 0.0
			for c in s.sheet_layer.find_children("*", "Control", true, false):
				if (c as Control).is_visible_in_tree():
					edge = maxf(edge, (c as Control).get_global_rect().end.x)
			expect(edge <= 375.5, "%s, Larger text: the %s sheet ends at %d of 375" % [code, s.sheets.page, edge])
	Display.set_large_text(false)
	print("not measured here for want of a font: ", skipped)
	expect(OS.get_name() == "Linux" or skipped.is_empty(), "every language is measured on a Mac")
	s.set_language("de")
	s.relocalize()
	s.sheets.open_menu()
	var anchor := s.find_child("DisplayContrastToggle", true, false)
	for t in s.sheet_layer.find_children("Display*Toggle", "BaseButton", true, false):
		anchor = t
	# Without a build's settings the kit adds no switch, so dress one with the kit's own function.
	var share := CheckButton.new()
	root.get_node("FoundryTelemetry")._dress(share)
	anchor.get_parent().add_child(share)
	expect(share.text == "Share anonymous usage statistics" and share.auto_translate_mode == Node.AUTO_TRANSLATE_MODE_ALWAYS and share.accessibility_name != "Share anonymous usage statistics",
		"the statistics switch speaks the player's language")
	s.set_language("")
	TranslationServer.set_locale("en")
	s.relocalize()
	s.sheets.close_sheets()

	# Android Back.
	for page in ["open_menu", "open_help"]:
		s.sheets.call(page)
		s._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		expect(not s.sheets.is_open(), "Back closes %s" % page)
	for open in [s.sheets.open_language, s.sheets.more.open_puzzles, s.sheets.more.open_players]:
		open.call()
		s._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		expect(s.sheets.page == "menu", "Back returns to the menu")
	expect(ProjectSettings.get_setting("application/config/quit_on_go_back") == false, "Godot does not quit on Back by itself")
	var urls: Array = []
	s.sheets.open_url = func(u: String) -> void: urls.append(u)
	for b in ["PrivacyButton", "SupportButton"]:
		(s.find_child(b, true, false) as Button).pressed.emit()
	expect(urls == ["https://runlumi.app/games/privacy/", "https://runlumi.app/games/four-in-a-row-table/"], "the links go to our pages: %s" % str(urls))
	s.sheets.close_sheets()

	# Expert thinks on a thread: the scene keeps running, and a new game drops the search.
	s.set_opponent("cpu", AI.EXPERT)
	s.instant = false
	s.start_game(1)
	s.tap_column(3)
	expect(s.busy and s.thinker != null, "Expert is thinking on its own thread")
	s.new_game()
	s.start_game(3)
	expect(not s.busy and s.thinker == null and s.my_turn(), "a new game does not wait for the old search")
	s.tap_column(3)
	var until := Time.get_ticks_msec() + 20000
	while s.busy and Time.get_ticks_msec() < until:
		await process_frame
	expect((s.st["moves"] as Array).size() == 2 and s.my_turn(), "Expert has answered, once")
	await create_timer(1.0).timeout
	expect((s.st["moves"] as Array).size() == 2, "and nothing else is played later")
	s.tap_column(2)
	s.queue_free()
	await _settle(5)
	Disc.skin = [0, 0]
	_clean()
	_done("players")
