extends SceneTree
## The legal links: the privacy policy and the terms are each one tap from the Ticket, which is
## one tap from the play screen, and they open exactly the runlumi.app pages.
## Prints checks=N failures=M.
const Save = preload("res://scripts/save.gd")
const Pal = preload("res://scripts/palette.gd")
const Display = preload("res://scripts/kit/display.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(40.0).timeout.connect(func() -> void:
		push_error("FAIL: watchdog")
		quit(1))
	call_deferred("_run")


func _done() -> void:
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)


func _scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	return scene

var opened: Array = []


func _run() -> void:
	Save.clear()
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var main := _scene()
	for i in 4: await process_frame
	main.open_url = func(url: String) -> void: opened.append(url)
	expect(Pal.PRIVACY_URL == "https://runlumi.app/games/privacy/" and Pal.TERMS_URL == "https://runlumi.app/games/terms/", "the two addresses are the runlumi.app pages")
	var ticket: Control = main.pages["ticket"]
	expect(not ticket.visible, "the Ticket is closed at first")
	main.stage.menu_btn.pressed.emit()
	for i in 3: await process_frame
	expect(ticket.visible, "one tap on the ticket button opens the Ticket")
	var privacy := ticket.find_child("PrivacyButton", true, false) as Button
	var terms := ticket.find_child("TermsButton", true, false) as Button
	for pair in [[privacy, Pal.PRIVACY_URL, "Privacy policy"], [terms, Pal.TERMS_URL, "Terms of Service"]]:
		var b: Button = pair[0]
		expect(b != null and b.is_visible_in_tree() and not b.disabled, "%s is on the Ticket" % pair[2])
		if b == null:
			continue
		expect(b.text == pair[2], "it says %s" % pair[2])
		expect(b.size.y >= 44.0 and b.size.x >= 44.0, "%s is a full touch target" % pair[2])
		opened.clear()
		b.pressed.emit()
		expect(opened == [pair[1]], "%s opens %s (%s)" % [pair[2], pair[1], str(opened)])
	expect(root.find_children("PrivacyButton", "BaseButton", true, false).size() == 1, "there is one Privacy policy button, not two")
	var footer := false
	for node in ticket.find_children("*", "Label", true, false):
		footer = footer or (node as Label).text.begins_with("No ads, no account. Plays offline. Sends anonymous usage statistics")
	expect(footer, "the Ticket says what the game does and does not do")
	for node in main.find_children("*", "Control", true, false):
		var text := str(node.get("text")).to_lower() if node.get("text") != null else ""
		for claim in ["no data collected", "no analytics", "no network", "no tracking", "nothing leaves"]:
			expect(not text.contains(claim), "nothing on screen claims '%s'" % claim)
	# In a build with statistics the switch sits under High contrast, on, and is bound to the kit.
	var t := root.get_node("/root/FoundryTelemetry")
	expect(ticket.find_child("DisplayHighContrastToggle", true, false) != null, "the anchor for the statistics switch is there")
	expect(t.available() or ticket.find_child("TelemetryShareToggle", true, false) == null, "without settings the switch is not shown")
	main.queue_free()
	await process_frame
	Save.clear()
	_done()
