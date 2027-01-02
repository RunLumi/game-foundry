extends TextureRect
## The checked oilcloth on the kitchen table: a small tile drawn once and repeated.

const Tokens = preload("res://scripts/theme.gd")

const TILE := 56


func _init() -> void:
	texture = _tile()
	stretch_mode = TextureRect.STRETCH_TILE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func _tile() -> ImageTexture:
	var img := Image.create(TILE, TILE, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var half := TILE / 2
	var base := Tokens.OILCLOTH
	var band := Tokens.OILCLOTH_CHECK
	for y in TILE:
		for x in TILE:
			var across := x < half
			var down := y < half
			var col := base
			if across and down:
				col = band
			elif across or down:
				col = base.lerp(band, 0.5)
			# The woven look: fine threads, and a thin cream line down the middle of each band.
			if (across or down) and (x + y) % 4 == 0:
				col = col.lightened(0.018)
			if x == half / 2 or y == half / 2:
				col = col.lerp(Tokens.PAPER, 0.07)
			var speck := rng.randf()
			if speck > 0.97:
				col = col.lightened(0.04)
			elif speck < 0.03:
				col = col.darkened(0.05)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
