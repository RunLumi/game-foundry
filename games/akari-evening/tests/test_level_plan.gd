extends SceneTree
## Level plan (DESIGN.md, Level plan): one idea at a time, ideas keep arriving.
## Ideas come from the board data (LevelPlan.ideas_in), not from an index table.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const LevelPlan = preload("res://scripts/level_plan.gd")
const MAX_GAP := 12
const TEST_BOARDS_AFTER_INTRO := 2

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func board_with_lamps(index: int) -> Dictionary:
	var puzzle: Dictionary = Factory.make(index)
	puzzle["lamps"] = Rules.lamps(Factory.reference_solution(index))
	return puzzle


func _initialize() -> void:
	var count: int = Factory.COUNT
	var tags: Array = []
	for index in range(count):
		tags.append(LevelPlan.ideas_in(board_with_lamps(index)))

	# (a) board 1 has the fewest ideas of all boards
	var fewest: int = 999
	for t in tags:
		fewest = mini(fewest, (t as Array).size())
	expect((tags[0] as Array).size() == fewest, "board 1 has the fewest ideas (%d)" % fewest)

	# (b) every board adds at most one idea not seen on an earlier board; (c) gaps
	var seen: Dictionary = {}
	var intro_boards: Array = []
	for index in range(count):
		var fresh: Array = []
		for tag in tags[index]:
			if not seen.has(tag):
				fresh.append(tag)
		expect(fresh.size() <= 1, "board %d adds at most one idea (%s)" % [index + 1, str(fresh)])
		if fresh.size() == 1:
			intro_boards.append([index + 1, fresh[0]])
		for tag in tags[index]:
			seen[tag] = true

	expect(not intro_boards.is_empty(), "the plan introduces ideas")
	if not intro_boards.is_empty():
		expect(int(intro_boards[0][0]) <= MAX_GAP, "the first idea arrives by board %d" % MAX_GAP)
		for i in range(1, intro_boards.size()):
			var gap: int = int(intro_boards[i][0]) - int(intro_boards[i - 1][0])
			expect(gap <= MAX_GAP, "idea gap before board %d is at most %d (was %d)" % [intro_boards[i][0], MAX_GAP, gap])
		var last: int = int(intro_boards[intro_boards.size() - 1][0])
		expect(last >= count - MAX_GAP, "the last new idea (board %d) falls at or after board %d" % [last, count - MAX_GAP])

	# every new idea is reused on the next boards (introduce, test, combine)
	for entry in intro_boards:
		var board: int = int(entry[0])
		var tag: String = str(entry[1])
		for follow in range(board + 1, mini(board + TEST_BOARDS_AFTER_INTRO, count) + 1):
			expect((tags[follow - 1] as Array).has(tag), "idea %s from board %d is used again on board %d" % [tag, board, follow])

	# (e) a house without a number is a wall, never a value: only the blank tags see it
	var blank_board: Dictionary = {"size": 4, "walls": [[0, -1], [5, -1], [10, 2], [15, -1]], "lamps": []}
	var blank_tags: Array = LevelPlan.ideas_in(blank_board)
	expect(blank_tags.has("blank") and not blank_tags.has("blank_four"), "three blank houses: blank yes, blank_four no")
	expect(blank_tags.has("blank_five") and blank_tags.has("blank_most"), "three blank houses against one number: blank_five and blank_most")
	expect(not blank_tags.has("zero") and not blank_tags.has("three") and not blank_tags.has("four"), "-1 is never read as a number")
	var most_board: Dictionary = {"size": 4, "walls": [[0, -1], [5, -1], [10, -1], [15, -1], [3, 1]], "lamps": []}
	expect(LevelPlan.ideas_in(most_board).has("blank_four") and LevelPlan.ideas_in(most_board).has("blank_most"), "four blank houses against one number: blank_four and blank_most")
	var many_numbers: Dictionary = {"size": 4, "walls": [[0, -1], [1, 1], [2, 1], [3, 1], [4, 1], [6, 1], [7, 1]], "lamps": []}
	expect(LevelPlan.ideas_in(many_numbers).has("blank") and not LevelPlan.ideas_in(many_numbers).has("blank_five"), "blank_five needs five numbers or fewer: six numbers do not get it")
	for tag in ["blank", "blank_four", "blank_most", "blank_five"]:
		expect(LevelPlan.IDEA_NAMES.has(tag), "the blank idea %s has a plain name" % tag)

	# (d) every tag has a plain name
	for t in tags:
		for tag in t:
			expect(LevelPlan.IDEA_NAMES.has(tag), "idea %s has a name" % tag)

	print("Idea schedule (board: new idea):")
	for entry in intro_boards:
		print("  %3d: %s (%s)" % [entry[0], entry[1], LevelPlan.IDEA_NAMES.get(entry[1], "?")])
	print("Level plan: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
