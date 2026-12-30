extends SceneTree
## Daily deal: the table has a year of unique deals, none on the numbered winnable list, and sampled
## entries are won; dates map to days; the flow parks and returns the numbered deal; a cleared daily
## is recorded and survives a reload; a missed day costs nothing and shows no streak. The menu links
## open the privacy policy and the support page; a parked deal already won goes to the next numbered one.
const R = preload("res://scripts/rules.gd")
const Solver = preload("res://scripts/solver.gd")
const Daily = preload("res://scripts/daily.gd")
const Table = preload("res://scripts/daily_deals.gd")
const Winnable = preload("res://scripts/winnable_deals.gd")
const SAVE := "user://pyramid_v1.json"
const PRIVACY := "https://runlumi.app/games/privacy/"
const SUPPORT := "https://runlumi.app/games/pyramid-table/"
const WATCHDOG_S := 55.0
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(WATCHDOG_S).timeout.connect(func() -> void:
		push_error("FAIL: daily watchdog")
		_clean()
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _spawn() -> Node:
	var s: Node = load("res://scenes/main.tscn").instantiate()
	s.instant = true
	root.add_child(s)
	return s


func _table() -> void:
	var deals: Array = Table.DEALS
	expect(deals.size() >= 365, "at least a year of daily deals (%d)" % deals.size())
	var seen := {}
	var listed := 0
	for d in deals:
		expect(int(d) >= 1 and int(d) <= 999999, "deal %d is in range" % d)
		seen[d] = true
		if Winnable.has(int(d)):
			listed += 1
	expect(seen.size() == deals.size(), "daily deals are unique")
	expect(listed == 0, "no daily deal is also on the numbered winnable list (%d overlap)" % listed)
	# Sampled entries: the solver wins each one, and its line replays to a win.
	for i in [0, 16, deals.size() / 2, deals.size() - 1]:
		var st := R.deal(int(deals[i]))
		var s := Solver.new()
		s.begin(st)
		var won := s.search(12000) == Solver.WON
		var cur := st
		if won:
			for m in s.line():
				if not R.can_move(cur, m):
					won = false
					break
				cur = R.apply(cur, m)
		expect(won and R.won(cur), "daily day %d (deal %d) is won by the solver" % [i, deals[i]])


func _dates() -> void:
	expect(Daily.day_index(2026, 12, 1) == 0, "START is day 0")
	expect(Daily.day_index(2026, 12, 17) == 16, "17 Dec 2026 is day 16")
	expect(Daily.day_index(2027, 1, 1) == 31, "new year is day 31")
	expect(Daily.day_index(2028, 3, 1) - Daily.day_index(2028, 2, 28) == 2, "leap day counted")
	var n: int = Table.DEALS.size()
	expect(Daily.deal_for(n) == Daily.deal_for(0), "days past the table cycle through it")
	expect(Daily.deal_for(-1) == Daily.deal_for(n - 1), "days before START still get a won deal")
	expect(Daily.mark([3, 1], 1) == [1, 3], "marking is unique and sorted")
	expect(Daily.mark([], 5).size() == 1, "marking adds a day")
	expect(Daily.week([10, 12, 16], 16) == [true, false, true, false, false, false, true], "week row marks the last seven days")


func _flow() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _spawn()
	await _settle(3)
	scene.today_override = 16
	scene.new_deal(42)
	scene._qa_play(5)
	var parked: String = R.key(scene.st)
	var played_before: int = scene.games_played
	scene.play_daily()
	expect(scene.daily_day == 16, "today's deal is open")
	expect(scene.deal_no == Daily.deal_for(16), "it is the table's deal for today")
	expect(scene.title_sub.text.begins_with("Daily deal"), "board label says Daily deal")
	expect(scene.games_played == played_before, "parking a numbered deal does not count it as played")
	scene._qa_play(1000)
	expect(scene.done, "the daily deal can be finished")
	expect(scene.daily_cleared.has(16), "cleared daily is recorded")
	expect(scene.daily_cleared_today(), "today shows as cleared")
	scene.next_deal()
	expect(scene.daily_day == -1 and scene.deal_no == 42, "back to the parked deal 42")
	expect(R.key(scene.st) == parked and scene.moves == 5, "the parked position is restored")
	# Reload: the cleared day and the home deal survive.
	scene.play_daily()
	scene.queue_free()
	await _settle(2)
	var again := _spawn()
	await _settle(3)
	again.today_override = 16
	expect(again.daily_cleared.has(16), "cleared daily survives a reload")
	expect(again.daily_day == 16, "an open daily deal survives a reload")
	again.next_deal()
	expect(again.deal_no == 42 and again.moves == 5, "parked deal survives a reload")
	# A missed day: the menu still opens, nothing is taken away.
	again.today_override = 40
	expect(not again.daily_cleared_today(), "a new day starts uncleared")
	expect(again.daily_cleared.has(16), "earlier cleared days are kept after a gap")
	again.sheets.open_menu()
	await process_frame
	var btn: Node = again.sheet_layer.find_child("DailyButton", true, false)
	expect(btn != null and (btn as Button).text == "Today's deal", "menu offers today's deal")
	var row: Node = again.sheet_layer.find_child("WeekRow", true, false)
	expect(row != null and (row as Control).accessibility_name.begins_with("This week: 0 of 7"), "week row has an accessible name")
	for l in again.sheet_layer.find_children("*", "Label", true, false):
		var t := (l as Label).text.to_lower()
		expect(not ("streak" in t or "lost" in t or "missed" in t), "no streak pressure: %s" % t)
	# The menu links open the privacy policy and the support page.
	var opened: Array = []
	again.sheets.open_url = func(u) -> void: opened.append(u)
	var privacy: Node = again.sheet_layer.find_child("PrivacyButton", true, false)
	var support: Node = again.sheet_layer.find_child("SupportButton", true, false)
	expect(privacy != null and support != null, "the menu has the privacy and support buttons")
	if privacy != null:
		(privacy as Button).pressed.emit()
	if support != null:
		(support as Button).pressed.emit()
	expect(opened == [PRIVACY, SUPPORT], "privacy and support open their pages (%s)" % str(opened))
	again.sheets.close_sheets()
	again.queue_free()
	await _settle(2)


## A numbered deal won first, then its daily: the daily's next button goes to the next numbered deal.
func _parked_won() -> void:
	_clean()
	var scene := _spawn()
	await _settle(3)
	scene.today_override = 20
	scene.new_deal(9)
	scene._qa_play(1000)
	expect(scene.done, "the numbered deal 9 is won before the daily is played")
	scene.play_daily()
	expect(scene.daily_day == 20, "the daily is open over a won numbered deal")
	scene._qa_play(1000)
	expect(scene.done and scene.daily_cleared.has(20), "the daily is cleared")
	scene.next_deal()
	var want := Winnable.next_after(9)
	expect(scene.daily_day == -1 and scene.deal_no == want, "after the daily, the next numbered deal %d, not deal 0 or the daily (got %d)" % [want, scene.deal_no])
	expect(scene.deal_no != 0 and not scene.done, "the next numbered deal is a fresh table")
	scene.queue_free()
	await _settle(2)
	_clean()


## A won deal, started again and put aside for the daily deal, still counts as one win.
func _counted_once() -> void:
	_clean()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 3:
		await process_frame
	scene.today_override = 16
	scene.new_deal(9)
	scene._qa_play(1000)
	expect(scene.done and scene.games_won == 1, "the deal is won once")
	scene.restart_deal()
	scene._qa_play(3)
	scene.play_daily()
	scene.next_deal()
	expect(scene.deal_no == 9 and scene.moves == 3, "the deal started again comes back")
	scene._qa_play(1000, 3)
	expect(scene.done and scene.games_won == 1 and scene.games_played == 1, "and is not counted again (%d of %d)" % [scene.games_won, scene.games_played])
	expect(scene.today() >= 0, "the day is never negative")
	scene.queue_free()
	await process_frame


func _run() -> void:
	_table()
	_dates()
	await _flow()
	await _parked_won()
	await _counted_once()
	_clean()
	print("test_daily: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
