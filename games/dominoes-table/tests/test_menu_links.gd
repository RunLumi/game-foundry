extends SceneTree
## The menu's two web links open exactly the runlumi.app addresses, and nothing else opens.
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(4)
	var opened: Array = []
	scene.sheets.open_url = func(url: String) -> void:
		opened.append(url)
	var key_before2: String = str(scene.round_no) + str(scene.scores)
	scene.sheets.open_menu()
	await _settle(2)
	var privacy := scene.sheet_layer.find_child("PrivacyButton", true, false) as Button
	var support := scene.sheet_layer.find_child("SupportButton", true, false) as Button
	expect(privacy != null and support != null, "the menu has a Privacy policy and a Support button")
	if privacy != null:
		privacy.pressed.emit()
	if support != null:
		support.pressed.emit()
	expect(opened == ["https://runlumi.app/games/privacy/", "https://runlumi.app/games/dominoes-table/"],
		"the links open the privacy page and the support page (%s)" % str(opened))
	expect(str(scene.round_no) + str(scene.scores) == key_before2, "the round is unchanged after the links")
	scene.queue_free()
	await _settle(2)
	print("test_menu_links: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
