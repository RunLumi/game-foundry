extends RefCounted
## Twenty-four pictures in wood inlay and four planks. Each picture is one file, cut by the board.

const COUNT := 24
const PLANKS := 4
## The name of each picture, as the "finished board" sheet and a screen reader say it.
const NAMES := ["Heron", "Lighthouse", "Fox", "Teapot", "Sailing boat", "Owl", "Pears", "Bridge",
	"Hare", "Balloon", "Cat", "Windmill", "Swans", "Mountain", "Bicycle", "Rooster",
	"Sunflowers", "Whale", "Stag", "Village", "Koi", "Violin", "Horse", "Moon and pines"]


static func picture(index: int) -> Texture2D:
	return _load("res://assets/pictures/%02d.webp" % posmod(index, COUNT))


static func plank(index: int) -> Texture2D:
	return _load("res://assets/pictures/plank_%d.webp" % posmod(index, PLANKS))


static func _load(path: String) -> Texture2D:
	return load(path) if ResourceLoader.exists(path) else null
