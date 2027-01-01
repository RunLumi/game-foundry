extends SceneTree
## The rules (scripts/lights.gd) and all 180 houses (data/houses.json): what one press switches; pressing twice
## changes nothing and the order never matters; the row is six streets of thirty connected fronts, no house twice in
## a street, the fewest presses rising along each street; the stored fewest presses of every house are found again
## by the game's own solver, that set really darkens the house, and for every house of up to 16 windows every set of
## windows is tried, so no smaller one exists; a state that cannot be darkened is answered with -1.
## tools/make_houses.py --check (Python) says whether the file is what the generator makes; it cannot run in here.
## Prints checks=N failures=M.

const Lights = preload("res://scripts/lights.gd")
const Houses = preload("res://scripts/houses.gd")
const Facade = preload("res://scripts/facade.gd")

## Every set of windows is tried up to this many windows (65,536 sets).
const BRUTE_MOST := 16

var checks := 0
var failures := 0
var brute := 0
var with_null := 0
var cannot := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 30:
			print("FAIL: ", what)


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		push_error("lights test watchdog")
		quit(1))
	rules()
	twice_and_order()
	the_row()
	fewest()
	cannot_be_done()
	print("every set tried for %d houses; %d of them have presses that change nothing; %d states that cannot be darkened were asked" % [brute, with_null, cannot])
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func rules() -> void:
	var f := Lights.front("##./###")
	expect(f["w"] == 3 and f["h"] == 2 and f["n"] == 5, "a front from text: 3 wide, 2 high, 5 windows")
	expect(f["cells"] == [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)], "windows are numbered row by row")
	expect(f["toggle"] == [0b00111, 0b01011, 0b01101, 0b11110, 0b11000], "a press switches the window and its neighbours that exist (%s)" % str(f["toggle"]))
	expect(Lights.around(f, Vector2i(2, 1)) == [Vector2i(2, 1), Vector2i(1, 1)], "the sky above is no neighbour")
	expect(Lights.bits_of(f, "01./110") == 0b01110, "lights from text")
	expect(Lights.bits_of(f, "111/111") == 0b11111, "a light where no window is does not count")
	expect(Lights.lights(f, 0, 0) == 0 and Lights.lights(f, 0b10101, 0) == 0b10101, "no press changes nothing")
	expect(Lights.lights(f, 0, 0b00001) == 0b00111, "one press from the dark")
	expect(Lights.lights(f, 0b00111, 0b00001) == 0, "and the same press puts it out")
	expect(Lights.lights(f, 0, 0b10001) == 0b11111, "two presses add up")
	expect(Lights.count(0) == 0 and Lights.count(0b1011) == 3 and Lights.count((1 << 42) - 1) == 42, "counting windows")
	var cross := Lights.front("###/###/###")
	expect(Lights.lights(cross, 0, 1 << 4) == Lights.bits_of(cross, "010/111/010"), "the middle of three by three lights a cross")
	expect(Lights.lights(cross, 0, 1) == Lights.bits_of(cross, "110/100/000"), "a corner has two neighbours")
	for i in int(cross["n"]):
		for j in int(cross["n"]):
			expect(bool(int(cross["toggle"][i]) >> j & 1) == bool(int(cross["toggle"][j]) >> i & 1), "if %d switches %d, %d switches %d" % [i, j, j, i])


## Pressing a window twice is the same as not pressing it, and presses in any order end the same.
func twice_and_order() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in Houses.count():
		var house: Dictionary = Houses.all()[i]
		var f: Dictionary = house["front"]
		var n := int(f["n"])
		for w in n:
			var once := Lights.lights(f, int(house["start"]), 1 << w)
			expect(once != int(house["start"]) and Lights.lights(f, once, 1 << w) == int(house["start"]), "house %d: pressing window %d twice changes nothing" % [i, w])
		var order: Array = []
		for w in n:
			if rng.randf() < 0.5:
				order.append(w)
		var set_bits := 0
		for w in order:
			set_bits |= 1 << w
		var want := Lights.lights(f, int(house["start"]), set_bits)
		for _round in 3:
			order.shuffle()  # uses the global generator; any order must give the same lights
			var s := int(house["start"])
			for w in order:
				s = Lights.lights(f, s, 1 << w)
			expect(s == want, "house %d: the order of presses does not matter" % i)
		# A press made three times is a press made once.
		var thrice := int(house["start"])
		for w in order + order + order:
			thrice = Lights.lights(f, thrice, 1 << w)
		expect(thrice == want, "house %d: three times is once" % i)


func _connected(f: Dictionary) -> bool:
	var seen := {f["cells"][0]: true}
	var todo: Array = [f["cells"][0]]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for n in Lights.around(f, c):
			if not seen.has(n):
				seen[n] = true
				todo.append(n)
	return seen.size() == int(f["n"])


func the_row() -> void:
	var all := Houses.all()
	expect(all.size() == 180 and Houses.count() == 180, "180 houses (%d)" % all.size())
	expect(Houses.STREETS.size() == 6 and Houses.EACH == 30, "six streets of thirty")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Houses.PATH))
	expect(raw["streets"].size() == 6 and int(raw["each"]) == 30, "the file says the same")
	for s in 6:
		expect(raw["streets"][s]["name"] == Houses.STREETS[s], "street %d is %s" % [s, Houses.STREETS[s]])
	expect(Houses.street_of(0) == 0 and Houses.street_of(29) == 0 and Houses.street_of(30) == 1 and Houses.street_of(179) == 5, "thirty houses, then the next street")
	expect(Houses.number(0) == 1 and Houses.number(29) == 30 and Houses.number(30) == 1 and Houses.number(179) == 30, "numbers on the doors run from 1 to 30")
	for i in all.size():
		var house: Dictionary = all[i]
		var f: Dictionary = house["front"]
		var street: Dictionary = raw["streets"][Houses.street_of(i)]
		var rows: PackedStringArray = str(house["mask"]).split("/")
		var even := true
		for row in rows:
			even = even and row.length() == rows[0].length() and row.replace("#", "").replace(".", "") == ""
		expect(even, "house %d: every row of the outline has the same length and only # and ." % i)
		expect(f["w"] == int(street["w"]) and f["h"] == int(street["h"]), "house %d is %d by %d like its street" % [i, street["w"], street["h"]])
		expect(f["w"] <= Lights.MOST and f["h"] <= Lights.MOST and int(f["n"]) <= 62, "house %d is not too large" % i)
		expect(int(f["n"]) >= 5, "house %d has windows enough (%d)" % [i, f["n"]])
		expect(_connected(f), "house %d: every window is reached from every other" % i)
		var top_row := false
		var bottom_row := false
		for c in f["cells"]:
			top_row = top_row or c.y == 0
			bottom_row = bottom_row or c.y == int(f["h"]) - 1
		expect(top_row and bottom_row, "house %d stands on the ground and reaches its full height" % i)
		var start := int(house["start"])
		expect(start > 0 and start < 1 << int(f["n"]), "house %d has a light on, and only in windows" % i)
		expect(Lights.bits_of(f, str(raw["houses"][i]["l"])) == start and Lights.count(start) == str(raw["houses"][i]["l"]).count("1"), "house %d: no light is written where no window is" % i)
		expect(int(house["par"]) >= 1 and int(house["par"]) <= int(f["n"]), "house %d: the fewest presses are a number of windows (%d)" % [i, house["par"]])
	# The streets are not one front with other lights: this many different fronts stand in each, and in the whole row.
	var fronts := {}
	var rooflines := {}
	for s in 6:
		var mine := {}
		for k in Houses.EACH:
			var house: Dictionary = all[s * Houses.EACH + k]
			mine[house["mask"]] = true
			fronts[house["mask"]] = true
			rooflines["%s of %d" % [Facade.tops_of(house["front"]), house["front"]["h"]]] = true
		expect(mine.size() >= 28, "%s has %d different fronts, need 28" % [Houses.STREETS[s], mine.size()])
	expect(fronts.size() == 178 and rooflines.size() == 52, "178 different fronts on 52 rooflines, as the store text and DESIGN.md say (%d, %d)" % [fronts.size(), rooflines.size()])
	for s in 6:
		var seen := {}
		for k in Houses.EACH:
			var house: Dictionary = all[s * Houses.EACH + k]
			var key := "%s %d" % [house["mask"], house["start"]]
			expect(not seen.has(key), "%s %d is not %s %d again" % [Houses.STREETS[s], k + 1, Houses.STREETS[s], int(seen.get(key, 0)) + 1])
			seen[key] = k
			if k > 0:
				expect(int(house["par"]) >= int(all[s * Houses.EACH + k - 1]["par"]), "%s %d needs no fewer presses than the house before" % [Houses.STREETS[s], k + 1])
		expect(int(all[s * Houses.EACH + 29]["par"]) > int(all[s * Houses.EACH]["par"]), "%s ends harder than it begins" % Houses.STREETS[s])
		if s > 0:
			expect(int(all[s * Houses.EACH]["par"]) > int(all[(s - 1) * Houses.EACH]["par"]), "%s begins harder than the street before" % Houses.STREETS[s])
	var first: Dictionary = all[0]
	expect(first["mask"] == "###/###/###" and int(first["par"]) == 1, "the first house is three by three and one press")
	expect(int(first["start"]) == Lights.bits_of(first["front"], "010/111/010"), "five windows lit in a cross")
	expect(Lights.shortest(first["front"], int(first["start"])) == 1 << 4, "and the press is in the middle")
	expect(int(all[179]["par"]) == 16 and int(all[150]["par"]) == 6, "Station Road runs from 6 presses to 16")


## Every set of windows, in an order in which each differs from the one before by a single window.
## Returns [the fewest presses that darken `start` or -1, a byte for every state: 1 when some set reaches it].
func _try_every_set(f: Dictionary, start: int) -> Array:
	var n := int(f["n"])
	var reached := PackedByteArray()
	reached.resize(1 << n)
	reached[0] = 1
	var toggle: Array = f["toggle"]
	var state := 0
	var set_bits := 0
	var size := 0
	var best := 0 if start == 0 else -1
	for k in range(1, 1 << n):
		var i := 0
		while not k >> i & 1:
			i += 1
		set_bits ^= 1 << i
		size += 1 if set_bits >> i & 1 else -1
		state ^= int(toggle[i])
		reached[state] = 1
		if state == start and (best < 0 or size < best):
			best = size
	return [best, reached]


func fewest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in Houses.count():
		var house: Dictionary = Houses.all()[i]
		var f: Dictionary = house["front"]
		var n := int(f["n"])
		var start := int(house["start"])
		var way := Lights.shortest(f, start)
		expect(way > 0, "house %d can be put to sleep" % i)
		expect(Lights.count(way) == int(house["par"]), "house %d: the solver finds %d presses, the file says %d" % [i, Lights.count(way), house["par"]])
		expect(Lights.lights(f, start, way) == 0, "house %d: pressing that set leaves every window dark" % i)
		expect(way < 1 << n, "house %d: the set names only windows" % i)
		# From anywhere on a shortest way, the rest of the way is as long as it should be.
		var some := way & rng.randi()
		var mid := Lights.lights(f, start, some)
		expect(Lights.count(Lights.shortest(f, mid)) == int(house["par"]) - Lights.count(some), "house %d: %d presses on, %d are left" % [i, Lights.count(some), int(house["par"]) - Lights.count(some)])
		if n > BRUTE_MOST:
			continue
		brute += 1
		var tried := _try_every_set(f, start)
		expect(int(tried[0]) == int(house["par"]), "house %d: of all %d sets of windows the smallest that works has %d, the file says %d" % [i, 1 << n, tried[0], house["par"]])
		var reached: PackedByteArray = tried[1]
		var out_of_reach := -1
		for s in reached.size():
			if reached[s] == 0:
				out_of_reach = s
				break
		if out_of_reach >= 0:
			with_null += 1
			cannot += 1
			expect(Lights.shortest(f, out_of_reach) == -1, "house %d: lights %d cannot be put out, and the solver says so" % [i, out_of_reach])
		# And some lights that can: the solver's answer works and no set is smaller.
		for _k in 6:
			var s := rng.randi_range(1, (1 << n) - 1)
			var answer := Lights.shortest(f, s)
			expect((answer == -1) == (reached[s] == 0), "house %d: lights %d can be put out or not, as trying says" % [i, s])
			if answer >= 0:
				expect(Lights.lights(f, s, answer) == 0, "house %d: the answer for lights %d works" % [i, s])
	expect(brute >= 60, "every set was tried for the two streets of small houses at least (%d)" % brute)
	# Larger houses: any lights made by presses can be put out with no more presses than made them.
	for i in range(60, Houses.count()):
		var f: Dictionary = Houses.all()[i]["front"]
		var pressed := rng.randi() & ((1 << int(f["n"])) - 1) & rng.randi()
		var s := Lights.lights(f, 0, pressed)
		var answer := Lights.shortest(f, s)
		expect(answer >= 0 and Lights.lights(f, s, answer) == 0 and Lights.count(answer) <= Lights.count(pressed), "house %d: %d presses are undone by %d" % [i, Lights.count(pressed), Lights.count(answer)])


## A full four by four front has four sets of presses that change nothing, so only one state in sixteen can be
## darkened. Every state is compared with what trying every set says.
func cannot_be_done() -> void:
	var f := Lights.front("####/####/####/####")
	var n := int(f["n"])
	var fewest_for := PackedByteArray()
	fewest_for.resize(1 << n)
	fewest_for.fill(255)
	fewest_for[0] = 0
	var state := 0
	var set_bits := 0
	var size := 0
	var idle := 0  # sets of presses that leave the dark house dark
	for k in range(1, 1 << n):
		var i := 0
		while not k >> i & 1:
			i += 1
		set_bits ^= 1 << i
		size += 1 if set_bits >> i & 1 else -1
		state ^= int(f["toggle"][i])
		if state == 0:
			idle += 1
		fewest_for[state] = mini(fewest_for[state], size)
	expect(idle == 15, "four by four: fifteen sets of presses change nothing (%d)" % idle)
	var can := 0
	for s in 1 << n:
		if fewest_for[s] != 255:
			can += 1
	expect(can == 4096, "four by four: one state in sixteen can be darkened (%d of 65536)" % can)
	var wrong := 0
	var asked := 0
	for s in range(0, 1 << n, 7):
		var answer := Lights.shortest(f, s)
		asked += 1
		if fewest_for[s] == 255:
			cannot += 1
			if answer != -1:
				wrong += 1
		elif answer < 0 or Lights.lights(f, s, answer) != 0 or Lights.count(answer) != fewest_for[s]:
			wrong += 1
	expect(wrong == 0, "four by four: %d states asked, the solver says -1 exactly where nothing works and the fewest everywhere else (%d differ)" % [asked, wrong])
	expect(Lights.shortest(f, 1) == -1, "four by four: one light in the corner cannot be put out")
	expect(Lights.shortest(f, 0) == 0, "a dark house needs no press")
	# A front with no idle presses: every state can be darkened.
	var small := Lights.front("###/###/###")
	for s in 1 << 9:
		var answer := Lights.shortest(small, s)
		expect(answer >= 0 and Lights.lights(small, s, answer) == 0, "three by three: lights %d can be put out" % s)
