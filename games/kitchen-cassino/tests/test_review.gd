extends "res://tests/base.gd"
## The store review request: a finished hand is the completion, the shared gate wants three on
## three days, and it is only ever asked from the receipt, never during play.

const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const PROBE := "user://probe_review.json"


func run() -> void:
	fresh_save()
	var today: int = ReviewBridge.local_day_ordinal()
	var file := FileAccess.open(PROBE, FileAccess.WRITE)
	file.store_string(JSON.stringify({"count": 2, "days": 2, "day": today - 1, "attempt_day": 0, "release": 0}))
	file.close()
	var asked := [0]
	await boot()
	app.review = ReviewBridge.new(PROBE, func() -> bool:
		asked[0] += 1
		return true)
	expect(app.review.load_state() and app.review.completions() == 2, "two hands on two earlier days")
	app.frozen = true
	app.game.completed = 2
	app.deal(true, 77)
	await settle(2)
	app.instant = false
	app.maybe_review()
	expect(asked[0] == 0, "never asked during play")
	app.instant = true
	while app.game.in_hand():
		app.game.play(Rules.legal_actions(app.game.hand)[0])
	app.hand_finished()
	app.hand_finished()
	expect(app.review.completions() == 3, "the finished hand counts, once")
	expect(asked[0] == 0, "nothing at the moment the last card falls")
	app.show_receipt()
	await settle(3)
	app.instant = false
	app.open_drawer()
	await settle(3)
	app.maybe_review()
	expect(asked[0] == 0, "not while the drawer is open")
	app.close_overlay()
	app.maybe_review()
	expect(asked[0] == 1, "asked once at rest on the receipt (%d)" % asked[0])
	app.maybe_review()
	expect(asked[0] == 1, "and not again")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROBE))
