extends RefCounted
## The pictures, in shelf order. Made by tools/make_gallery.py from art/pictures.json: change it there.
## `shapes` are the figures sawn out of the picture; small cuts use the first three, large ones all six.

const PICTURES := [
	{"id": "umbrellas", "title": "Fourteen Umbrellas",
		"line": "Thirteen people were on time.",
		"shapes": ["umbrella", "snail", "key", "bird", "bell", "heart"]},
	{"id": "lock", "title": "The Lock Keeper's Tea",
		"line": "The kettle boils at four. Boats may wait.",
		"shapes": ["teapot", "fish", "key", "duck", "leaf", "cup"]},
	{"id": "bookcat", "title": "The Bookshop Cat",
		"line": "Nothing is for sale before noon.",
		"shapes": ["cat", "key", "cup", "moon", "mushroom", "bell"]},
	{"id": "harbour", "title": "Harbor Before Breakfast",
		"line": "The cat has already eaten.",
		"shapes": ["boat", "fish", "anchor", "bird", "star", "key"]},
	{"id": "pears", "title": "The Pear Thief",
		"line": "He leaves the stalks. The hare says nothing.",
		"shapes": ["pear", "leaf", "hare", "snail", "butterfly", "acorn"]},
	{"id": "viaduct", "title": "The Night Train",
		"line": "Third carriage: someone is still reading.",
		"shapes": ["moon", "star", "bell", "hare", "house", "fish"]},
	{"id": "greenhouse", "title": "Greenhouse in Snow",
		"line": "Outside, minus nine. Inside, lemons.",
		"shapes": ["leaf", "butterfly", "pear", "bird", "snail", "cup"]},
	{"id": "clocks", "title": "The Clock Mender's Window",
		"line": "He is still looking for the hands.",
		"shapes": ["bell", "key", "moon", "bird", "star", "cat"]},
	{"id": "bees", "title": "The Bee Village",
		"line": "One of them has asked for a sea view.",
		"shapes": ["house", "butterfly", "leaf", "heart", "hare", "bell"]},
	{"id": "kites", "title": "Kite Day",
		"line": "Nobody looked at the sea all day.",
		"shapes": ["fish", "star", "bird", "heart", "anchor", "umbrella"]},
	{"id": "mushrooms", "title": "Mushroom Weather",
		"line": "It rained on Tuesday. This is Thursday.",
		"shapes": ["mushroom", "snail", "acorn", "leaf", "hare", "cat"]},
	{"id": "balloon", "title": "The Balloon Mender",
		"line": "One stitch at a time. The band is resting.",
		"shapes": ["heart", "bird", "key", "house", "cup", "star"]},
	{"id": "bluekitchen", "title": "The Blue Kitchen",
		"line": "The soup needs an hour. So do you.",
		"shapes": ["teapot", "pear", "fish", "cup", "cat", "leaf"]},
	{"id": "washday", "title": "Wash Day at the Lighthouse",
		"line": "Dry in ten minutes, if you can catch it.",
		"shapes": ["anchor", "boat", "bird", "umbrella", "bell", "duck"]},
	{"id": "allotment", "title": "The Prize Squash",
		"line": "The neighbor has measured it twice.",
		"shapes": ["snail", "butterfly", "pear", "house", "duck", "mushroom"]},
	{"id": "owls", "title": "Owls at the Observatory",
		"line": "They were here first and know most of it.",
		"shapes": ["moon", "star", "bird", "key", "cat", "acorn"]},
	{"id": "river", "title": "Sunday on the River",
		"line": "Nobody rowed very far.",
		"shapes": ["boat", "duck", "umbrella", "cup", "fish", "heart"]},
	{"id": "quilts", "title": "The Quilt Shop",
		"line": "She only came in for thread.",
		"shapes": ["heart", "cat", "butterfly", "house", "bird", "teapot"]},
	{"id": "doors", "title": "The Painted Doors",
		"line": "One of them is still wet.",
		"shapes": ["key", "house", "cat", "bell", "umbrella", "leaf"]},
	{"id": "skaters", "title": "The Pond Holds",
		"line": "Somebody had to go first.",
		"shapes": ["bell", "star", "hare", "mushroom", "anchor", "moon"]},
	{"id": "picnic", "title": "Ants Not Pictured",
		"line": "There were four hundred.",
		"shapes": ["cup", "pear", "butterfly", "teapot", "hare", "mushroom"]},
	{"id": "lanterns", "title": "Lantern Night",
		"line": "The last one was lit by the first to arrive.",
		"shapes": ["star", "moon", "boat", "leaf", "duck", "heart"]},
	{"id": "seeds", "title": "The Seed Merchant",
		"line": "Four hundred drawers, and he knows them all.",
		"shapes": ["acorn", "leaf", "key", "snail", "pear", "bird"]},
	{"id": "ducks", "title": "Right of Way",
		"line": "They looked both ways. They just didn't care.",
		"shapes": ["duck", "umbrella", "bell", "fish", "acorn", "boat"]},
]


static func count() -> int:
	return PICTURES.size()


static func index_of(id: String) -> int:
	for i in PICTURES.size():
		if PICTURES[i]["id"] == id:
			return i
	return -1


static func picture(i: int) -> Texture2D:
	return load("res://assets/pictures/%s.jpg" % PICTURES[i]["id"])


static func thumb(i: int) -> Texture2D:
	return load("res://assets/thumbs/%s.jpg" % PICTURES[i]["id"])
