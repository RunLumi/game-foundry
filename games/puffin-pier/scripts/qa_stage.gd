extends RefCounted
## QA hooks for the play screen: stages a named moment, for tests, tools/qa_shot.gd and the store
## pictures. Every position comes out of a rally the simulation really played.
## Modes: launch, mid, rally, goal, win, solved, lost, wait, two, bells, light, pier, menu, help, tableN.
## Options follow "+": day, dusk, large, contrast, or a language code, as in "mid+dusk+de".

const Sim = preload("res://scripts/sim.gd")
const Brain = preload("res://scripts/brain.gd")
const Pier = preload("res://scripts/pier.gd")
const I18n = preload("res://scripts/i18n.gd")
const Display = preload("res://scripts/kit/display.gd")


static func reset(h, seed_no: int) -> void:
	h.instant = true
	h.remove_meta("near")
	h.remove_meta("far")
	h.data["finished"] = maxi(1, int(h.data["finished"]))
	h.open_table(posmod(seed_no, Pier.count()), false, true)


## `n` quarter seconds of play, the near side played by a bird too.
static func play(h, n: int, skill: int = 21, seed_no: int = 5) -> void:
	if not h.has_meta("near"):
		var fresh := Brain.new()
		fresh.setup(0, Pier.skill(skill), seed_no)
		h.set_meta("near", fresh)
	var near: Brain = h.get_meta("near")
	var was: bool = h.instant
	h.instant = true
	for _i in n * 30:
		if h.phase != h.PLAY:
			break
		near.think(h.sim)
		h.view.at[0] = h.sim.target[0]
		if h.two():
			if not h.has_meta("far"):
				var far := Brain.new()
				far.setup(1, Pier.skill(18), seed_no + 1)
				h.set_meta("far", far)
			h.get_meta("far").think(h.sim)
			h.view.at[1] = h.sim.target[1]
		h.advance(Sim.STEP)
	h.instant = was


## Plays until a side has `near` and `far` goals or more in all.
static func _until(h, total: int, seed_no: int, skill: int = 21) -> void:
	var guard := 0
	while h.phase == h.PLAY and h.sim.goals[0] + h.sim.goals[1] < total and guard < 4000:
		play(h, 1, skill, seed_no + guard)
		guard += 1


static func _stand(h, table: int, lamps: int, for_two: bool = false) -> void:
	h.instant = true
	h.remove_meta("near")
	h.remove_meta("far")
	var won := {}
	for k in lamps:
		won[str(k)] = 3
	h.data["won"] = won
	h.data["finished"] = maxi(1, lamps)
	h.open_table(table, for_two, true)


static func enter(h, mode: String) -> void:
	var options := mode.split("+")
	mode = options[0]
	var redo := false
	for i in range(1, options.size()):
		var o := options[i]
		if o in ["day", "dusk"]:
			h.data["look"] = o
			redo = true
		elif o == "large":
			Display.set_large_text(true)
		elif o == "contrast":
			Display.set_high_contrast(true)
		elif I18n.is_known(o):
			h.data["lang"] = o
			redo = true
	if redo:
		h.rebuild()
	Display.apply(h)
	_stage(h, mode)
	h.instant = DisplayServer.get_name() == "headless"
	h.render()


## A moment in play with fingers on the table, as a player sees it; nothing runs on by itself.
static func _hold(h) -> void:
	h.render()
	h.set_process(false)


static func _stage(h, mode: String) -> void:
	if mode.begins_with("table") and mode.substr(5).is_valid_int():
		_stand(h, clampi(int(mode.substr(5)), 0, Pier.count() - 1), 0)
		return
	match mode:
		"mid":
			_stand(h, 9, 9)
			_until(h, 3, 40)
			play(h, 6, 21, 3)
			_hold(h)
		"rally":
			_stand(h, 3, 3)
			_until(h, 2, 11)
			play(h, 9, 21, 7)
			_hold(h)
		"goal":
			_stand(h, 8, 8)
			_until(h, 4, 21, 29)
			h.view.let_go()
			h.view.flash = 1.0
			_hold(h)
		"wait":
			_stand(h, 7, 7)
			_until(h, 3, 5)
			play(h, 7, 21, 9)
			h.view.let_go()
		"win", "solved":
			_stand(h, 5, 5)
			_until(h, 99, 30, 29)
		"lost":
			_stand(h, 26, 12)
			_until(h, 99, 30, 0)
		"two":
			_stand(h, 6, 8, true)
			_until(h, 3, 17, 18)
			play(h, 7, 18, 9)
			_hold(h)
		"bells":
			_stand(h, 17, 16)
			_until(h, 3, 60)
			play(h, 8, 21, 13)
			_hold(h)
		"light":
			_stand(h, 29, 28)
			_until(h, 3, 80, 29)
			play(h, 7, 29, 15)
			_hold(h)
		"pier":
			_stand(h, 15, 14)
			h.data["won"]["18"] = 1
			h.sheets.open_pier()
		"menu":
			h.sheets.open_menu()
		"help":
			h.sheets.open_help()
