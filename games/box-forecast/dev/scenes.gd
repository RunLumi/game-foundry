extends RefCounted
## The red box as a whole, for the icon and the store banners. Called by render_art.gd.

const Solids = preload("res://dev/solids.gd")

var art = null
var world: Node3D


## The painted sky with its boat, as a picture for the lid. With `clearing` the storm stands on the left and goes over
## into `storm` on the right; that is the picture behind the box on the banners.
func painting(dims: Vector2i, storm: float, sun_side: float = 0.0, flags: bool = false, clearing: bool = false, boat_at: Vector2 = Vector2(0.40, 0.815), tall: float = 120.0, sea: float = 0.80, sun_x: float = 0.74) -> ImageTexture:
	var vp := SubViewport.new()
	vp.size = dims
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	art.root.add_child(vp)
	var r := ColorRect.new()
	r.size = dims
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sky.gdshader")
	m.set_shader_parameter("storm", storm)
	m.set_shader_parameter("area", Vector2(dims))
	m.set_shader_parameter("clock", sun_side)
	m.set_shader_parameter("sea_level", sea)
	if clearing:  # a wide picture: smaller clouds, all above the horizon, and the sun clear of the box
		var broad := Shader.new()
		broad.code = m.shader.code.replace("mix(0.16, 0.40, l / 2.0)", "mix(0.07, 0.21, l / 2.0)").replace("mix(0.64, 0.20, l / 2.0)", "mix(%.3f, %.3f, l / 2.0)" % [sea * 0.84, sea * 0.24]).replace("wide * 0.74", "wide * %.3f" % sun_x)
		m.shader = broad
	r.material = m
	vp.add_child(r)
	if clearing:
		var bad := ColorRect.new()
		bad.size = dims
		var over := ShaderMaterial.new()
		over.shader = Shader.new()
		over.shader.code = m.shader.code.replace("COLOR = vec4(col, 1.0);", "COLOR = vec4(col, 1.0 - smoothstep(0.10, 0.62, UV.x + (noise(p * 3.0) - 0.5) * 0.10));")
		for what in [["storm", 0.86], ["area", Vector2(dims)], ["clock", sun_side + 3.0], ["sea_level", sea]]:
			over.set_shader_parameter(what[0], what[1])
		bad.material = over
		vp.add_child(bad)
	var k := dims.y / tall * 1.25
	var boat := Node2D.new()
	boat.position = Vector2(dims) * boat_at
	boat.scale = Vector2(k, k)
	boat.rotation = 0.03 + storm * 0.12
	vp.add_child(boat)
	for part in [[[Vector2(-0.7, -3), Vector2(0.7, -3), Vector2(0.7, -26), Vector2(-0.7, -26)], "#3A2A20"], [[Vector2(1.4, -5), Vector2(1.4, -24), Vector2(14, -6)], "#FFF6E0"],
			[[Vector2(-1.4, -6), Vector2(-1.4, -21), Vector2(-10, -6)], "#E6DAC0"], [[Vector2(-12, -4), Vector2(13, -4), Vector2(9, 3), Vector2(-9, 3)], "#C8321F"]]:
		var p := Polygon2D.new()
		p.polygon = PackedVector2Array(part[0])
		p.color = Color(part[1])
		p.antialiased = true
		boat.add_child(p)
	if flags:
		var last := Vector2(0, dims.y * 0.02)
		for i in range(1, 12):
			var t := i / 11.0
			var next := Vector2(dims.x * t, dims.y * (0.02 + 0.5 * t * (1.0 - t)))
			var line := Line2D.new()
			line.points = PackedVector2Array([last, next])
			line.width = dims.y * 0.008
			line.default_color = Color("#12283F")
			vp.add_child(line)
			var mid := (last + next) / 2.0
			var f := Polygon2D.new()
			var half := dims.x / 11.0 * 0.36
			f.polygon = PackedVector2Array([mid + Vector2(-half, 0), mid + Vector2(half, 0), mid + Vector2(0, dims.y * 0.15)])
			f.color = Color(["#FFC21F", "#FFFDF6", "#C8321F", "#14466B"][i % 4])
			f.antialiased = true
			vp.add_child(f)
			last = next
	for _i in 4:
		await art.process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.generate_mipmaps()
	vp.queue_free()
	return ImageTexture.create_from_image(img)


func wood(dims: Vector3, at: Vector3, color: Color = Solids.RED, r: float = 0.05, parent: Node3D = null) -> MeshInstance3D:
	return Solids.node(Solids.soft_box(dims, r, 4), Solids.painted(color, 0.42), parent if parent != null else world, at)


## A box with `columns` plates in each of `rows` rails. `state`: plate -> 0 stands, 1 chosen, 2 down.
func box(columns: int, numbers: Array, state: Dictionary, sky: Texture2D, lid_tall: float, well_deep: float) -> void:
	var w := columns * 1.02 + 0.24
	var rim := 0.20
	var rows := numbers.size()
	var step := 0.66  # each rail stands this much higher and farther back
	var deep := rows * 0.95 + well_deep
	var inside := Color("#5A1A12")
	# floor and rails
	wood(Vector3(w + 2 * rim, 0.16, deep + 2 * rim), Vector3(0, -0.08, deep / 2.0))
	Solids.node(Solids.soft_box(Vector3(w, 0.03, deep), 0.01, 2), Solids.painted(inside, 0.8), world, Vector3(0, 0.01, deep / 2.0))
	for r in rows:
		var high := (rows - 1 - r) * step
		var z := r * 0.95
		if high > 0.0:
			wood(Vector3(w, high, 0.95), Vector3(0, high / 2.0, z + 0.475), Color("#7A2216"), 0.02)
		wood(Vector3(w, 0.07, 0.10), Vector3(0, high + 0.035, z + 0.86), Color("#B32C1A"), 0.02)
		var row: Array = numbers[r]
		for k in row.size():
			var n: int = row[k]
			var how: int = state.get(n, 0)
			var p := Solids.plate(str(n), Solids.YELLOW if how == 1 else Solids.CREAM, Solids.NAVY, art.font)
			world.add_child(p)
			p.position = Vector3((k - (row.size() - 1) / 2.0) * 1.02, high + 0.02, z + (0.62 if how < 2 else 0.80))
			p.rotation_degrees.x = -11.0 if how < 2 else -87.0
			if how == 1:
				p.position += Vector3(0, 0.05, 0.10)
	if rows > 1:
		wood(Vector3(w + 2 * rim, (rows - 1) * step + 0.46, rim), Vector3(0, ((rows - 1) * step + 0.46) / 2.0, -rim / 2.0))
	# sides
	for s in [-1, 1]:
		wood(Vector3(rim, 0.42 + (rows - 1) * step * 0.45, deep + 2 * rim), Vector3(s * (w + rim) / 2.0, 0.21 + (rows - 1) * step * 0.225, deep / 2.0))
	wood(Vector3(w + 2 * rim, 0.30, rim), Vector3(0, 0.15, deep + rim / 2.0))
	# the lid, leaning back on its hinges
	var lid := Node3D.new()
	lid.position = Vector3(0, (rows - 1) * step + 0.42, -0.12)
	lid.rotation_degrees.x = -9.0
	world.add_child(lid)
	wood(Vector3(w + 2 * rim, lid_tall + 2 * rim, 0.12), Vector3(0, lid_tall / 2.0 + rim, -0.12), Solids.RED, 0.04, lid)
	for s in [-1, 1]:
		wood(Vector3(rim, lid_tall + 2 * rim, 0.34), Vector3(s * (w + rim) / 2.0, lid_tall / 2.0 + rim, 0.02), Solids.RED, 0.05, lid)
		wood(Vector3(w + 2 * rim, rim, 0.34), Vector3(0, lid_tall / 2.0 + rim + s * (lid_tall + rim) / 2.0, 0.02), Solids.RED, 0.05, lid)
	var panel := PlaneMesh.new()
	panel.size = Vector2(w, lid_tall)
	panel.orientation = PlaneMesh.FACE_Z
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = sky
	paint.roughness = 0.85
	paint.emission_enabled = true
	paint.emission_texture = sky
	paint.emission_energy_multiplier = 0.42
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	Solids.node(panel, paint, lid, Vector3(0, lid_tall / 2.0 + rim, -0.05))
	var brass := Solids.paint(Color("#E0B050"), 0.28, 0.0, 0.85)
	for x in [-0.32, 0.32]:
		var h := Solids.node(Solids.soft_box(Vector3(0.52, 0.13, 0.13), 0.06, 5), brass, world, Vector3(x * w, (rows - 1) * step + 0.50, 0.06))
		h.rotation_degrees.x = 20


func die(value: int, at: Vector3, turn: float, size: float = 0.72) -> Node3D:
	var d := Solids.die()
	world.add_child(d)
	d.position = at + Vector3(0, size / 2.0, 0)
	d.basis = (Basis(Vector3.UP, deg_to_rad(turn)) * Solids.show(value)).scaled(Vector3.ONE * size)
	return d


func quay(color: Color) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(120, 120)
	Solids.node(mesh, Solids.paint(color, 0.9), world, Vector3(0, -0.165, 0))


## Planks of an old pier, running away from us.
func pier(front: float, back: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	wood(Vector3(31, 0.1, front - back - 0.2), Vector3(0, -0.52, (front + back) / 2.0), Color("#4A3626"))  # no sea between the planks
	for i in range(-14, 15):
		var tone := Color("#9C7B5C").lerp(Color("#7E6149"), rng.randf())
		var p := wood(Vector3(front - back, 0.3, 1.02), Vector3(i * 1.07, -0.33 + rng.randf() * 0.02, (front + back) / 2.0), tone, 0.05)
		p.rotation_degrees.y = 90


## The weather behind everything, as wide as the picture.
func backdrop(sky: Texture2D, cam: Camera3D, far: float, dims: Vector2, shift: float = 0.0) -> void:
	var tall := 2.0 * far * tan(deg_to_rad(cam.fov / 2.0))
	var mesh := QuadMesh.new()
	mesh.size = Vector2(tall * dims.x / dims.y, tall)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = sky
	var n := Solids.node(mesh, m, cam, Vector3(0, tall * shift, -far))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func shoot(a, args: PackedStringArray) -> void:
	art = a
	var shot := args[0]
	var w := int(args[2])
	var h := int(args[3])
	var sea := Color("#0F7C86")
	var clear := shot == "icon_fg"
	var sky: ImageTexture
	var wide: ImageTexture
	match shot:
		"icon", "icon_fg":
			sky = await painting(Vector2i(1400, 760), 0.10, 7.0, false, false, Vector2(0.27, 0.455), 150.0, 0.44)
		"icon_bg":
			var flat := Image.create(w, h, false, Image.FORMAT_RGB8)
			flat.fill(sea)
			flat.save_png(args[1])
			art.quit()
			return
		"search":
			sky = await painting(Vector2i(2600, 1150), 0.16, 4.0)
			wide = await painting(Vector2i(w, h), 0.0, 2.0, false, true, Vector2(0.10, 0.505), 330.0, 0.49, 0.87)
		"play":  # Google Play: the box on the right, room for the name on the left
			sky = await painting(Vector2i(2600, 1150), 0.10, 4.0)
			wide = await painting(Vector2i(w, h), 0.0, 2.0, false, true, Vector2(0.10, 0.625), 330.0, 0.61, 0.93)
		"header":
			sky = await painting(Vector2i(2600, 1150), 0.0, 4.0, true)
			wide = await painting(Vector2i(w, h), 0.0, 2.0, false, true, Vector2(0.155, 0.525), 300.0, 0.51, 0.80)
	art.stage(Vector2i(w, h), clear)
	world = art.world
	var env: Environment = art.light(1.05, Vector3(-42, 38, 0), 0.50, sea)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06
	match shot:
		"icon", "icon_fg":
			if not clear:
				quay(sea)
			box(3, [[7, 8, 9]], {8: 1}, sky, 1.55, 0.92)
			die(5, Vector3(-0.62, 0.02, 1.50), 16, 0.66)
			die(3, Vector3(0.58, 0.02, 1.54), -24, 0.66)
			var k := 1.0 if shot == "icon" else 1.42
			art.camera(Vector3(0.0, 5.6, 9.0), Vector3(0, 0.84, 0.42), 22.6 * k)
		"search":
			pier(9.0, -2.2)
			box(5, [[1, 2, 3, 4, 5], [6, 7, 8, 9]], {4: 1, 5: 1, 1: 2, 7: 2}, sky, 2.35, 1.35)
			die(5, Vector3(-0.85, 0.02, 2.62), 16, 0.80)
			die(4, Vector3(0.55, 0.02, 2.70), -22, 0.80)
			var cam: Camera3D = art.camera(Vector3(-0.9, 5.9, 13.4), Vector3(0, 1.25, 0.6), 33.0)
			backdrop(wide, cam, 40.0, Vector2(w, h), 0.03)
		"play":
			pier(9.0, -2.2)
			box(3, [[7, 8, 9]], {8: 1}, sky, 1.62, 0.92)
			die(5, Vector3(-0.62, 0.02, 1.50), 16, 0.66)
			die(3, Vector3(0.58, 0.02, 1.54), -24, 0.66)
			var cam: Camera3D = art.camera(Vector3(-2.5, 3.9, 9.2), Vector3(-1.75, 0.98, 0.3), 24.0)
			backdrop(wide, cam, 40.0, Vector2(w, h), 0.04)
		"header":
			pier(9.0, -2.2)
			box(5, [[1, 2, 3, 4, 5], [6, 7, 8, 9]], {1: 2, 2: 2, 3: 2, 4: 2, 5: 2, 6: 2, 7: 2, 8: 2, 9: 1}, sky, 2.45, 1.35)
			die(6, Vector3(-0.95, 0.02, 2.62), 16, 0.80)
			die(3, Vector3(0.45, 0.02, 2.72), -22, 0.80)
			var cam: Camera3D = art.camera(Vector3(1.2, 5.3, 15.6), Vector3(0.0, 1.38, 0.5), 27.5)
			backdrop(wide, cam, 40.0, Vector2(w, h), 0.04)
	env.ssao_intensity = 2.2
	var img: Image = await art.picture()
	if not clear:
		img.convert(Image.FORMAT_RGB8)
	img.save_png(args[1])
	print("saved ", args[1])
	art.quit()
