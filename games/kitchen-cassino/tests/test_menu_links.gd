extends "res://tests/base.gd"
## Every object on the home table leads somewhere and back again; the drawer holds the
## switches, the privacy policy (opened at the games' page) and, in a build that sends
## statistics, the switch that stops them. No test run opens a browser.

const Telemetry = preload("res://scripts/telemetry/telemetry.gd")
const Core = preload("res://scripts/telemetry/telemetry_core.gd")
const Store = preload("res://scripts/telemetry/telemetry_store.gd")
const KEY := "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8" # published test key
const SWITCHES := ["Opt_sound", "Opt_haptics", "Opt_large", "Opt_four", "Opt_sweeps", "Opt_to_11", "Opt_calm"]


func run() -> void:
	var opened: Array = []
	var telemetry := root.get_node("FoundryTelemetry")
	telemetry.open_url = func(address: String) -> void: opened.append(address)
	fresh_save()
	await boot()
	await places()
	await drawer(opened)
	await statistics(telemetry)


func places() -> void:
	await press("RecipeCardProp")
	expect(app.overlay != null and app.overlay.name == "RecipeCard", "the recipe card opens the rules")
	await press("CloseRecipe")
	expect(app.overlay == null and app.screen_name == "home", "and closes")
	await press("ReceiptPad")
	expect(app.screen_name == "pad", "the receipt pad opens the score and tally")
	await press("BackButton")
	expect(app.screen_name == "home", "back to the table")
	await press("Mug")
	expect(app.overlay != null and app.overlay.name == "Drawer", "the mug opens the drawer")
	await press("CloseDrawer")
	await press("Mug")
	await press("OutsideDrawer")
	expect(app.overlay == null, "a tap on the table shuts the drawer")
	app.frozen = true
	await press("Deck")
	expect(app.screen_name == "play", "the deck deals")
	await press("HomeButton")
	expect(app.screen_name == "home" and app.game.in_hand(), "the table keeps the hand")
	expect((find("DeckWords") as Label).text == I18n.t("Carry on"), "and the deck offers to carry on")
	var seed_before: int = app.game.hand["seed"]
	await press("NewGameTag")
	expect(app.screen.asking >= 0, "a new game asks first")
	await press("NoteNo")
	expect(app.game.hand["seed"] == seed_before, "keep playing keeps it")
	await press("Seat2")
	expect(app.screen.asking == 2, "so does picking another relative")
	await press("NoteYes")
	expect(app.screen_name == "play" and app.game.opponent == 2 and app.game.hand["seed"] != seed_before, "yes deals against them")
	expect(find("TheirName") != null, "their name is across the table")


func drawer(opened: Array) -> void:
	app.show_home()
	await press("Mug")
	await settle(4)
	for name in SWITCHES:
		var b := find(name) as Button
		expect(b != null and b.toggle_mode and b.accessibility_name != "", "the drawer has the switch %s" % name)
		var on := b.button_pressed
		await press(name)
		await settle(3)
		expect((find(name) as Button).button_pressed != on, "%s flips and stays flipped" % name)
		await press(name)
		await settle(3)
	expect(Feedback.sound_on and Feedback.haptics_on, "sound and vibration are back on")
	var speed := int(app.game.settings["speed"])
	await press("Opt_speed")
	await settle(3)
	expect(int(app.game.settings["speed"]) == (speed + 1) % 3, "the pace changes")
	expect(find("Language") is OptionButton and (find("Language") as OptionButton).item_count >= 2, "a language picker")
	await press("ShuffleButton")
	expect((find("ShuffleText") as Label).visible, "how the shuffle works is written out")
	await settle(4)
	var links := app.find_children("PrivacyButton", "Button", true, false)
	expect(links.size() == 1, "one privacy policy button (%d)" % links.size())
	if links.size() == 1:
		expect(links[0].size.y >= 44 and links[0].accessibility_name != "", "big enough and named")
		links[0].pressed.emit()
		expect(opened == [Telemetry.PRIVACY_URL], "it opens the games' privacy page (%s)" % [opened])
	expect(Telemetry.PRIVACY_URL == "https://runlumi.app/games/privacy/", "the address")
	expect(app.find_children("TelemetryShareToggle", "BaseButton", true, false).is_empty(), "no statistics switch in a build that sends nothing")
	for file in DirAccess.get_files_at("res://scripts"):
		if file.ends_with(".gd"):
			expect(not FileAccess.get_file_as_string("res://scripts/" + file).contains("shell_open"), "%s opens nothing itself" % file)


func statistics(telemetry: Node) -> void:
	app.close_overlay()
	telemetry.core = Core.new({"endpoint": "https://statistics.example.test", "key": KEY, "kid": "v1", "app": "com.example.game",
		"environment": "development", "platform": "windows", "version": "1.0.0", "os": "11", "device": "desktop", "locale": "en"},
		Store.new("user://probe_telemetry.json"))
	telemetry.core.set_consent(true)
	# The autoload only makes its timers when it starts with a configuration.
	if telemetry._flush_timer == null:
		telemetry._flush_timer = Timer.new()
		telemetry._heartbeat_timer = Timer.new()
		telemetry._http = HTTPRequest.new()
		for node in [telemetry._flush_timer, telemetry._heartbeat_timer, telemetry._http]:
			telemetry.add_child(node)
	await press("Mug")
	await settle(5)
	var switch := find("TelemetryShareToggle") as CheckButton
	expect(switch != null and switch.button_pressed, "a build that sends statistics shows the switch, on")
	if switch == null:
		return
	expect(switch.size.y >= 44, "big enough")
	switch.button_pressed = false
	await settle(2)
	expect(not telemetry.consent(), "off stops the statistics")
	switch.button_pressed = true
	await settle(2)
	expect(telemetry.consent(), "and on starts them again")
	telemetry.set_consent(false)
	expect(app.find_children("PrivacyButton", "Button", true, false).size() == 1, "still one privacy button")
