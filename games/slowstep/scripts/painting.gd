extends RefCounted
## The 24 pictures. The seed of a walk decides which one it uncovers. Six kinds of landscape, four of
## each: a walk of 1.0 keeps the kind of landscape it had (seed modulo 6).

const COUNT: int = 24
const NAMES: Array = [
    "Tea Hills", "River Boat", "Birch Wood", "Fishing Cove", "Snow Village", "Rope Bridge",
    "Barley Hills", "Stone Bridge", "Two Deer", "Lighthouse", "Village Well", "Waterfall",
    "Sheep Hills", "Grey Heron", "Bamboo Path", "Pine Island", "Water Mill", "Three Cranes",
    "Cherry Hills", "Water Lilies", "Red Maples", "Whale Bay", "Rice Terraces", "Moon Pass",
]


static func index_for(seed_value: int) -> int:
    return posmod(seed_value, COUNT)


static func name_key(index: int) -> String:
    return NAMES[posmod(index, COUNT)]


static func file(index: int, small: bool = false) -> String:
    return "res://art/%s/%02d.webp" % ["small" if small else "full", posmod(index, COUNT)]
