extends "res://tests/harness.gd"
## Contrast (QA checklist U4, X4) on every screen of the game, not only the first: each visible
## text control reaches 4.5:1 against the surface behind it (3:1 for text of 24 px and more),
## and 7:1 with High contrast on; switching it off gives the design's own colours back.
## The measuring is the kit's (Display.contrast_failures). The palette tokens that are only
## ever drawn (card inks, chalk on slate in drawings) are measured as pairs at the end.
const Chalk = preload("res://scripts/chalk.gd")
const NORMAL := 4.5
const LARGE := 3.0
const HIGH := 7.0


func run() -> void:
	label = "contrast"
	fresh()
	var main: Node = await launch()
	for screen: String in SCREENS:
		await visit(main, screen)
		var low := Display.contrast_failures(main, NORMAL, LARGE)
		expect(low.is_empty(), "%s: text contrast is at least %.1f:1 (large %.1f:1); low: %s" % [screen, NORMAL, LARGE, "; ".join(low)])
		Display.set_high_contrast(true)
		Display.apply(main)
		await settle(2)
		var high := Display.contrast_failures(main, HIGH, HIGH)
		expect(high.is_empty(), "%s: High contrast reaches %.1f:1; low: %s" % [screen, HIGH, "; ".join(high)])
		Display.set_high_contrast(false)
		Display.apply(main)
		await settle(2)
		var again := Display.contrast_failures(main, NORMAL, LARGE)
		expect(again.size() == low.size(), "%s: switching High contrast off restores the design colours" % screen)
	await quit_scene(main)
	# Drawn pairs (no Label involved): [ink, surface, least ratio, what].
	var pairs := [
		[Chalk.CHALK, Chalk.SLATE, 7.0, "chalk on slate"],
		[Chalk.CHALK_SOFT, Chalk.SLATE, 7.0, "soft chalk on slate"],
		[Chalk.RED_CHALK, Chalk.SLATE, 4.5, "red chalk on slate"],
		[Chalk.BRASS, Chalk.SLATE, 4.5, "brass on slate"],
		[Chalk.BRASS_INK, Chalk.BRASS, 7.0, "writing on brass"],
		[Chalk.WOOD_INK, Chalk.BEECH, 7.0, "writing on the table"],
		[Chalk.PAPER_INK, Chalk.PAPER, 7.0, "black suits on card stock"],
		[Chalk.CARD_RED, Chalk.PAPER, 4.5, "red suits on card stock"],
		[Chalk.CARD_BLUE, Chalk.PAPER, 4.5, "blue diamonds on card stock"],
		[Chalk.CARD_GREEN, Chalk.PAPER, 4.5, "green clubs on card stock"],
		[Chalk.CARD_BACK_LINE, Chalk.CARD_BACK, 3.0, "the back's lattice"],
		[Chalk.CHALK, Color("#4A2F18"), 7.0, "chalk on the table's buttons"],
	]
	for p: Array in pairs:
		var r := Display.ratio(p[0], p[1])
		expect(r >= float(p[2]), "%s is %.2f:1, at least %.1f:1" % [p[3], r, float(p[2])])
	fresh()
