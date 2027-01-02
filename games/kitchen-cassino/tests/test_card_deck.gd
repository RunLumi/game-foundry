extends "res://tests/base.gd"
## The printed deck (AGENTS.md "Playing cards must look like real cards"): 52 different faces
## and a back, rank and suit in two corners, the right pips for 2 to 10, a large ace, mirrored
## court figures, rounded stock, a four-colour option, a name for every card, and an index
## that stays in sight and at least 16 px at the smallest size the table uses.

const CardArt = preload("res://scripts/card_art.gd")
const CardView = preload("res://scripts/card_view.gd")
const BuildView = preload("res://scripts/build_view.gd")
const FeltLayout = preload("res://scripts/felt_layout.gd")
const Words = preload("res://scripts/words.gd")

const SIZES := [Vector2(44, 62), Vector2(52, 74), Vector2(72, 102), Vector2(86, 122)]


func run() -> void:
	for sz in SIZES:
		for large in [false, true]:
			Tokens.large = large
			faces(sz)
	Tokens.large = false
	back()
	colours()
	await drawn()


func text_of(ops: Array) -> String:
	var out := PackedStringArray()
	for op in ops:
		out.append(str(op))
	return "".join(out)


func faces(sz: Vector2) -> void:
	var seen := {}
	var courts := {}
	for card in 52:
		var ops: Array = CardArt.plan(card, sz, false)
		expect(not ops.is_empty(), "card %d has a face" % card)
		seen[text_of(ops)] = card
		var index := ops.filter(func(o: Dictionary) -> bool: return o.get("part") == "index")
		expect(index.size() == 2 and index[0]["text"] == CardArt.rank_text(card) and index[1]["text"] == CardArt.rank_text(card)
			and index[0]["turned"] != index[1]["turned"], "card %d has its rank in two corners" % card)
		expect(index.size() == 2 and (index[0]["pos"] + index[1]["pos"]).is_equal_approx(sz), "the second corner is the first turned about")
		expect(index.size() == 2 and index[0]["size"] >= 16, "the index is %d px at %s" % [index[0]["size"], sz])
		var suits := ops.filter(func(o: Dictionary) -> bool: return o.get("part") == "index_suit")
		var above := 0
		var below := 0
		for op in suits:
			if (op["pts"] as PackedVector2Array)[0].y < sz.y / 2.0:
				above += 1
			else:
				below += 1
		expect(above > 0 and above == below, "card %d has its suit in both corners" % card)
		var rank := Rules.rank(card)
		if rank >= 1 and rank <= 9:
			var places := {}
			for op in ops:
				if op.get("part") == "pip":
					places[op["pip"]] = true
					for p in op["pts"]:
						expect(Rect2(Vector2.ZERO, sz).has_point(p), "a pip of %d stays on the card" % card)
			expect(places.size() == rank + 1, "card %d has %d pips (%d)" % [card, rank + 1, places.size()])
		elif rank == 0:
			var ace := ops.filter(func(o: Dictionary) -> bool: return o.get("part") == "ace")
			var box := Rect2(sz / 2.0, Vector2.ZERO)
			for op in ace:
				if op["op"] == "poly":
					for p in op["pts"]:
						box = box.expand(p)
			expect(not ace.is_empty() and box.size.x >= sz.x * 0.3, "ace %d has one large pip" % card)
		else:
			var top := ops.filter(func(o: Dictionary) -> bool: return o.get("part") == "court" and o["half"] == 0)
			var bottom := ops.filter(func(o: Dictionary) -> bool: return o.get("part") == "court" and o["half"] == 1)
			expect(top.size() > 20 and top.size() == bottom.size(), "court %d is a drawn figure, twice (%d)" % [card, top.size()])
			var mirrored := true
			for i in mini(top.size(), bottom.size()):
				var a: PackedVector2Array = top[i]["pts"]
				var b: PackedVector2Array = bottom[i]["pts"]
				for k in a.size():
					mirrored = mirrored and (a[k] + b[k]).is_equal_approx(sz)
			expect(mirrored, "court %d is mirrored" % card)
			var figure := PackedStringArray()
			for op in top:
				figure.append(str(op["pts"].size()))
			courts[rank] = "".join(figure)
	expect(seen.size() == 52, "52 different faces at %s (%d)" % [sz, seen.size()])
	expect(courts.size() == 3 and courts[10] != courts[11] and courts[11] != courts[12] and courts[10] != courts[12], "jack, queen and king differ")
	# An index stays clear of the next card in a build.
	var step := BuildView.step(2, sz.x)
	expect(sz.x * 0.03 + sz.x * 0.26 <= step + 0.01, "a build's step (%.1f) leaves the index in sight" % step)


func back() -> void:
	for sz in SIZES:
		var ops: Array = CardArt.back_plan(sz)
		expect(ops.filter(func(o: Dictionary) -> bool: return o.get("part") == "lattice").size() > 10, "the back has a fine pattern")
		expect(ops.any(func(o: Dictionary) -> bool: return o.get("part") == "peg"), "and the peg in the middle")
		expect(CardArt.radius(sz) >= 4, "rounded corners")
		for card in 52:
			expect(text_of(CardArt.plan(card, sz, false)) != text_of(ops), "the back is not a face")


func colours() -> void:
	var two := {}
	var four := {}
	for suit in 4:
		two[CardArt.ink_of(suit * 13, false)] = true
		four[CardArt.ink_of(suit * 13, true)] = true
	expect(two.size() == 2 and four.size() == 4, "two colours, or four with the switch")


func drawn() -> void:
	fresh_save()
	var holder := Control.new()
	root.add_child(holder)
	var names := {}
	var painted := [0]
	for card in 52:
		var view := CardView.new()
		view.setup(card, Vector2(52, 74), card % 2 == 0)
		view.position = Vector2(card % 7 * 54, card / 7 * 76)
		view.draw.connect(func() -> void: painted[0] += 1)
		holder.add_child(view)
		expect(view.accessibility_name == Words.card_name(card), "card %d is named" % card)
		expect(view.accessibility_name.to_lower().ends_with(["clubs", "diamonds", "hearts", "spades"][Rules.suit(card)]), "by its suit: %s" % view.accessibility_name)
		expect(view.accessibility_name.get_slice(" ", 0) == ["Ace", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten", "Jack", "Queen", "King"][Rules.rank(card)], "and its rank")
		names[view.accessibility_name] = true
	expect(names.size() == 52, "52 different names")
	await settle(4)
	expect(painted[0] >= 52, "every face was painted (%d)" % painted[0])
	holder.queue_free()
	await settle(2)
