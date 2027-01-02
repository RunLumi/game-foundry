extends "res://tests/harness.gd"
## The ? button is on every screen, opens the rules in three illustrated steps, explains every
## mark on the tray, says why the last shown tap was shown, and closes back to where you were.

const PieceIcon = preload("res://scripts/piece_icon.gd")
const TrayView = preload("res://scripts/tray_view.gd")


func run() -> void:
	label = "help_sheet"
	fresh()
	var main := await launch()
	main.state.coach_done = true
	for screen in ["play", "home"]:
		if screen == "home":
			main.show_home()
			await settle()
		var button := find(main, "HelpButton")
		expect(button != null and button.size.x >= 44 and button.size.y >= 44, "a 44 point ? on %s" % screen)
		expect(button.accessibility_name == "Help", "it is named Help")
		await tap(button)
		expect(main.sheet_kind == "help", "it opens on %s" % screen)
		var icons: Array = []
		var pictures: Array = []
		_collect_kind(main.sheet, icons, pictures)
		var kinds := {}
		var ringed := false
		for icon in icons:
			kinds[icon.kind] = true
			ringed = ringed or icon.alone
		expect(kinds.size() == Rules.KINDS and ringed, "every kind and the dashed ring are in the key")
		expect(pictures.size() == 2, "two pictures of the tray (%d)" % pictures.size())
		for picture in pictures:
			expect(Rules.alone(picture.board).is_empty(), "no picture shows a stray ring: %s" % str(picture.board))
		await tap(find(main, "CloseButton"))
		expect(main.sheet_kind == "" and main.screen == screen, "and closes back to %s" % screen)
	main.show_play()
	await settle()
	main.show_way()
	main.open_sheet("help")
	await settle()
	var why := find(main.sheet, "Why")
	expect(why != null and why.text == main.why and why.text != "", "Why that tap is answered")
	await drop(main)


func _collect_kind(node: Node, icons: Array, pictures: Array) -> void:
	if node is PieceIcon:
		icons.append(node)
	if node is TrayView:
		pictures.append(node)
	for child in node.get_children():
		_collect_kind(child, icons, pictures)
