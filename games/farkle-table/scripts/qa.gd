extends RefCounted
## States for screenshots and tests. Nothing here runs in normal play.

const R = preload("res://scripts/rules.gd")
const Match = preload("res://scripts/match.gd")
const MODES := ["launch", "mid", "hint", "farkle", "computer", "four", "win", "sheet", "pad", "padmany", "rules", "opponents", "people", "fair", "help", "menu", "language", "backup"]


static func show(g: Control, mode: String) -> void:
	g.clock.stop()
	g.sheets.close_all()
	g.screen.show_typing = false
	g.coach = g.COACH_STEPS
	g.house = R.preset("table")
	g.on_pad = false
	g.note = ""
	g.lost_dice = []
	g.hint_mask = 0
	g.mask = 0
	_match(g, [-1, 1], [[550, 300], [0, 750], [1100, 0], [450, 600]])
	match mode:
		"launch":
			g.coach = 0
			_match(g, [-1, 1], [])
		"mid":
			_dice(g, [1, 4, 4, 2, 4, 6], 0)
			g.mask = 0b010110
		"hint":
			_dice(g, [1, 4, 4, 2, 4, 6], 0)
			g.show_hint()
		"farkle":
			_match(g, [-1, -1], [[550, 300], [0, 750], [1100, 0], [450, 600]])
			g.game.points = 650
			g.game.left = 3
			g.game.dice = [2, 3, 6]
			g._farkled(3)
		"computer":
			g.game.seat = 1
			_dice(g, [5, 5, 3, 2, 5, 6], 0)
			g.note = ""
		"four":
			_match(g, [-1, 0, 2, 3], [[550, 300, 0, 750], [0, 400, 1200, 500], [1100, 350, 0, 0], [450, 300, 900, 650]])
			_dice(g, [1, 5, 2, 3], 350)
		"win":
			_match(g, [-1, 1], [[1550, 300], [0, 1750], [2100, 0], [1450, 1600], [0, 900], [2600, 0], [700, 1300], [1700, 0]])
			g.game.luck = [1240.0, -610.0]
			g.game.slips = [180.0, 420.0]
			g.game.worst = {"cost": 90.0, "dice": [1, 5, 2, 3], "total": 250, "rest": 3, "banked": true, "best_mask": 1, "best_total": 200, "best_rest": 3, "best_bank": false}
			g.game.winner = 0
			g.note = ""
		"pad", "padmany", "sheet":
			_pad(g, 4 if mode != "padmany" else 7)
	g.render()
	match mode:
		"win": g.sheets.open_result(false)
		"sheet": g.sheets.open_sheet(false)
		"rules": g.sheets.open_rules(false)
		"opponents": g.sheets.open_opponents(false)
		"people": g.sheets.open_people(false)
		"fair":
			g.records.faces = [[412, 398, 405, 421, 390, 402], [377, 391, 384, 369, 402, 380]]
			g.records.farkles = [61, 55]
			g.records.expected = [59.6, 57.2]
			g.sheets.open_fair(false)
		"help": g.sheets.open_help(false)
		"menu": g.sheets.open_menu(false)
		"language": g.sheets.open_language(false)
		"backup": g.sheets.open_backup(false)


static func _match(g: Control, who: Array, turns: Array) -> void:
	g.game = Match.new()
	g.game.start(g.house, who, 77)
	for row in turns:
		for points in row:
			if not g.game.over():
				g.game.finish(points)


static func _dice(g: Control, dice: Array, points: int) -> void:
	g.game.dice = dice
	g.game.left = dice.size()
	g.game.points = points
	if points > 0:
		g.game.kept = [1, 1, 1].slice(0, 6 - dice.size())


static func _pad(g: Control, people: int) -> void:
	g.pad = load("res://scripts/pad.gd").new()
	g.pad.start(g.house, ["Rosa", "Tom", "Ines", "Karl", "Mia", "Leo", "Ada"].slice(0, people))
	var turns := [450, 0, 1000, 300, 650, 1150, 0, 500, 350, 800, 0, 1500, 250, 600, 400, 950, 300, 0]
	for t in turns:
		if t > 0:
			g.pad.type_points(t)
			g.pad.bank()
		else:
			g.pad.farkle()
	for v in [1, 5]:
		g.pad.add(v)
	g.pad.roll_on()
	for v in [4, 4, 4]:
		g.pad.add(v)
	g.on_pad = true
