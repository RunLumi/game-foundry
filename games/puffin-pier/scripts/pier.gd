extends RefCounted
## The pier: thirty tables in five stretches of six, and the five birds who play on them. Every table
## is the same for both sides (turn it round and it is itself). Order and skill are measured, not
## guessed: tools/measure.gd plays them, tests/test_pier.gd checks them.

const PER_STRETCH := 6
const STRETCHES := 5
const YOU := -1

## How each stretch's bird starts and ends its six tables; the tables between are in between.
const SKILL := [
	[{"late": 44, "legs": 62.0, "aim": 30.0, "bank": 0.0, "bold": 0.25, "home": 17.0},
		{"late": 36, "legs": 84.0, "aim": 22.0, "bank": 0.0, "bold": 0.32, "home": 17.0}],
	[{"late": 34, "legs": 90.0, "aim": 20.0, "bank": 0.05, "bold": 0.35, "home": 18.0},
		{"late": 28, "legs": 112.0, "aim": 16.0, "bank": 0.1, "bold": 0.42, "home": 18.0}],
	[{"late": 27, "legs": 116.0, "aim": 15.0, "bank": 0.15, "bold": 0.45, "home": 19.0},
		{"late": 21, "legs": 142.0, "aim": 12.0, "bank": 0.2, "bold": 0.52, "home": 19.0}],
	[{"late": 20, "legs": 143.0, "aim": 12.0, "bank": 0.22, "bold": 0.52, "home": 19.0},
		{"late": 18, "legs": 152.0, "aim": 11.0, "bank": 0.26, "bold": 0.56, "home": 20.0}],
	[{"late": 17, "legs": 156.0, "aim": 10.5, "bank": 0.28, "bold": 0.58, "home": 20.0},
		{"late": 14, "legs": 176.0, "aim": 9.0, "bank": 0.35, "bold": 0.65, "home": 21.0}],
]

## Half of each table; the other half is the same, turned round. p: post, b: bell [x, y, radius],
## r: bar [x1, y1, x2, y2]. y runs from the far rail (0) to the middle (75).
const TABLES := [
	{}, {"p": [[0, 75, 7]]}, {"p": [[24, 75, 5]]}, {"p": [[50, 75, 6]]}, {"p": [[22, 62, 4]]}, {"p": [[80, 56, 5], [50, 75, 4]]},
	{"p": [[26, 60, 5], [74, 60, 5]]}, {"p": [[18, 75, 5], [38, 75, 5]]}, {"p": [[50, 62, 5]]}, {"p": [[22, 48, 5], [50, 75, 6]]},
	{"p": [[30, 66, 5], [70, 54, 5]]}, {"p": [[25, 56, 5], [75, 56, 5], [50, 75, 5]]},
	{"b": [[50, 75, 7]]}, {"b": [[24, 62, 6]]}, {"b": [[20, 75, 6], [50, 75, 5]]}, {"b": [[76, 54, 6], [30, 66, 5]]},
	{"b": [[50, 60, 6]], "p": [[20, 75, 5]]}, {"b": [[24, 54, 6], [76, 54, 6]], "p": [[50, 75, 5]]},
	{"r": [[36, 75, 64, 75]]}, {"r": [[34, 62, 46, 62]]}, {"r": [[24, 56, 38, 66]]}, {"r": [[0, 75, 20, 75]]},
	{"r": [[66, 50, 78, 62]], "p": [[50, 75, 5]]}, {"r": [[0, 60, 10, 60], [40, 75, 60, 75]]},
	{"b": [[50, 75, 6]], "r": [[0, 62, 10, 62]]}, {"b": [[24, 58, 5]], "r": [[60, 64, 76, 56]]}, {"p": [[22, 50, 5]], "b": [[50, 62, 6]]},
	{"r": [[22, 64, 34, 54]], "b": [[74, 62, 5]]}, {"r": [[0, 75, 20, 75]], "b": [[50, 58, 6]]},
	{"b": [[50, 75, 7], [22, 56, 5]], "r": [[70, 56, 82, 64]]},
]


static func count() -> int:
	return TABLES.size()


static func stretch_of(i: int) -> int:
	return i / PER_STRETCH


## {"posts": [[Vector2, radius, bell]], "bars": [[Vector2, Vector2, radius]]}, both halves.
static func layout(i: int) -> Dictionary:
	var posts: Array = []
	var bars: Array = []
	var t: Dictionary = TABLES[i]
	for kind in ["p", "b"]:
		for q in t.get(kind, []):
			if q[2] > 0:
				_both(posts, [Vector2(q[0], q[1]), float(q[2]), kind == "b"])
	for q in t.get("r", []):
		var a := Vector2(q[0], q[1])
		var b := Vector2(q[2], q[3])
		var turned := [_round(b), _round(a), 2.5]
		bars.append([a, b, 2.5])
		if a.distance_to(turned[0]) > 0.01 or b.distance_to(turned[1]) > 0.01:
			bars.append(turned)
	return {"posts": posts, "bars": bars}


static func _round(p: Vector2) -> Vector2:
	return Vector2(100, 150) - p


static func _both(out: Array, post: Array) -> void:
	out.append(post)
	var other := _round(post[0])
	if other.distance_to(post[0]) > 0.01:
		out.append([other, post[1], post[2]])


static func skill(i: int) -> Dictionary:
	var pair: Array = SKILL[stretch_of(i)]
	var t := float(i % PER_STRETCH) / float(PER_STRETCH - 1)
	var out := {}
	for k in pair[0]:
		out[k] = lerpf(pair[0][k], pair[1][k], t)
	return out
