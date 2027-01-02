extends "res://tests/base.gd"
## Android's Back. Android 16 reports a Back key twice within a frame (a swipe or the button on
## the screen only once), and one press must never go back two steps or leave from an open sheet.

var left := 0


func run() -> void:
	fresh_save()
	await boot()
	app.quit_app = func() -> void: left += 1
	app.open_drawer()
	await settle()
	await back_key(2)
	expect(app.overlay == null and left == 0, "a Back key reported twice closes the drawer and stays")
	app.open_recipe(0)
	await settle()
	await back_key(1)
	expect(app.overlay == null and left == 0, "a Back reported once closes the recipe card")
	app.open_drawer()
	await settle()
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	await back_key(1)
	expect(app.overlay == null and left == 0, "the second report may come one frame later")
	app.qa_mode("pack")
	await settle()
	app.close_overlay()
	await settle()
	expect(app.screen_name == "pack", "the opened pack is on screen")
	await back_key(2)
	expect(app.screen_name == "receipt" and left == 0, "a Back key reported twice goes one step, pack to receipt")
	await back_key(2)
	expect(app.screen_name == "home" and left == 0, "then one step home")
	await back_key(2)
	expect(left == 1, "at home with nothing open it leaves, once")


func back_key(reports: int) -> void:
	for i in reports:
		app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await settle()
