extends SceneTree
## Store art from a real finished board: the game's own drawing is the ground, with houses, trees,
## raised stops and trams standing on it in morning light.
## Run windowed: Godot --rendering-method forward_plus --path games/numberlink-paths
##   --script res://tools/render_art.gd -- <header|search|feature|icon> <out.png> <w> <h>
const Boards = preload("res://scripts/boards.gd")
const Town = preload("res://scripts/town.gd")
const P = preload("res://scripts/palette.gd")
const TEX := 2400
const INDEX := {"header": 505, "search": 356, "feature": 356, "icon": 112}

var world: Node3D
var town: Town
var level: Dictionary
var u := 0.5  # one square
var a_feature := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var shot := a[0]
	a_feature = shot == "feature"
	level = Boards.make(INDEX[shot])
	var flat := SubViewport.new()
	flat.size = Vector2i(TEX, TEX)
	flat.size_2d_override = Vector2i(600, 600)
	flat.size_2d_override_stretch = true
	flat.transparent_bg = true
	flat.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(flat)
	town = Town.new()
	town.still = true
	town.picture = true
	town.houses = false
	town.size = Vector2(600, 600)
	flat.add_child(town)
	town.open(level, Boards.answer(level))
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := flat.get_texture().get_image()
	image.generate_mipmaps()
	var face := ImageTexture.create_from_image(image)

	var vp := SubViewport.new()
	vp.size = Vector2i(int(a[2]), int(a[3]))
	vp.msaa_3d = Viewport.MSAA_8X
	vp.positional_shadow_atlas_size = 8192
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	world = Node3D.new()
	vp.add_child(world)
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
	_light()
	_ground(face)
	_houses()
	_stops(face)
	_trams()
	match shot:
		"header":
			_camera(Vector3(-1.2, 4.7, 4.5), Vector3(0.0, 0, 0.33), 35.0)
		"search":
			_camera(Vector3(0.9, 4.7, 3.9), Vector3(0, 0, 0.26), 42.0)
		"icon":
			_camera(Vector3(-0.5, 4.6, 2.3), Vector3(0, 0, 0.05), 32.0)
		_:
			_camera(Vector3(-1.7, 4.6, 3.7), Vector3(-1.25, 0, 0.22), 42.0)
	for i in 12:
		await process_frame
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	var out := vp.get_texture().get_image()
	out.convert(Image.FORMAT_RGB8)
	out.save_png(a[1])
	quit()


func _camera(at: Vector3, to: Vector3, fov: float) -> void:
	var c := Camera3D.new()
	c.fov = fov
	world.add_child(c)
	c.look_at_from_position(at, to)


func _light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#A9C7C4")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#CFE0EA")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.5
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.22
	env.adjustment_contrast = 1.05
	env.ssao_enabled = true
	env.ssao_radius = 0.25
	var e := WorldEnvironment.new()
	e.environment = env
	world.add_child(e)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#FFEBC8")
	sun.light_energy = 1.25
	sun.light_angular_distance = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 16.0
	world.add_child(sun)
	sun.look_at_from_position(Vector3(-5, 5.2, -2.5), Vector3.ZERO)


func _paint(color: Color, rough: float = 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic_specular = 0.25
	return m


func _mesh(mesh: Mesh, at: Vector3, material: Material, turn: float = 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.position = at
	m.rotation.y = turn
	world.add_child(m)
	return m


## Where a point of the drawing lies in the world: the board is centred, one square is `u` wide.
func _place(at: Vector2) -> Vector3:
	var p := (at - Vector2(300, 300)) / town._side * u
	return Vector3(p.x, 0, p.y)


func _ground(face: Texture2D) -> void:
	var w: float = level["w"] * u
	var h: float = level["h"] * u
	var slab := BoxMesh.new()
	slab.size = Vector3(w + 0.16, 0.22, h + 0.16)
	_mesh(slab, Vector3(0, -0.115, 0), _paint(Color("#B7A885")))
	var plane := PlaneMesh.new()
	plane.size = Vector2(600, 600) / town._side * u
	var top := _paint(Color.WHITE, 0.85)
	top.albedo_texture = face
	top.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	top.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mesh(plane, Vector3(0, 0.001, 0), top)
	var lawn := PlaneMesh.new()
	lawn.size = Vector2(80, 80)
	_mesh(lawn, Vector3(0, -0.22, 0), _paint(Color("#8FB08A")))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 420:  # a wood around the town
		var at := Vector3(rng.randf_range(-8, 8), -0.22, rng.randf_range(-9, 5))
		if a_feature and at.x < 0.0 and at.z < 3.2 and at.z > -3.6:
			continue  # room for the words
		if absf(at.x) > w * 0.5 + 0.35 or absf(at.z) > h * 0.5 + 0.35:
			_tree(at, rng.randf_range(0.10, 0.2), rng.randf())


func _tree(at: Vector3, r: float, tone: float) -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = r * 0.16
	trunk.bottom_radius = r * 0.2
	trunk.height = r * 1.2
	_mesh(trunk, at + Vector3(0, r * 0.6, 0), _paint(Color("#7A5A3C")))
	var crown := SphereMesh.new()
	crown.radius = r
	crown.height = r * 2.1
	_mesh(crown, at + Vector3(0, r * 1.75, 0), _paint(Color("#5E8A4E").lerp(Color("#93B567"), tone)))


func _houses() -> void:
	var w: int = level["w"]
	for y in range(1, int(level["h"])):
		for x in range(1, w):
			var kind := (x * 7 + y * 13 + x * y * 5 + int(level["stops"][0][0])) % 9
			var at := _place(town._origin + Vector2(x, y) * town._side)
			if kind in [0, 3, 4, 7]:
				_tree(at, u * 0.14, kind / 7.0)
				continue
			var s := u * 0.25
			var wall := BoxMesh.new()
			var tall := s * (0.75 + 0.12 * (kind % 4))
			wall.size = Vector3(s, tall, s)
			_mesh(wall, at + Vector3(0, tall * 0.5, 0), _paint(Color("#FFF6E2")))
			var roof := PrismMesh.new()
			roof.size = Vector3(s * 1.22, s * 0.62, s * 1.22)
			_mesh(roof, at + Vector3(0, tall + s * 0.31, 0), _paint(P.ROOFS[kind % P.ROOFS.size()].lightened(0.05)), PI * 0.5 * (kind % 2))


## Each stop a low round platform; its top is cut from the drawing.
func _stops(face: Texture2D) -> void:
	for k in level["stops"].size():
		for cell in level["stops"][k]:
			var at := _place(town.spot(cell))
			var r := u * 0.40
			var base := CylinderMesh.new()
			base.top_radius = r
			base.bottom_radius = r
			base.height = 0.06
			base.radial_segments = 64
			_mesh(base, at + Vector3(0, 0.03, 0), _paint(P.RAIL))
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			tool.set_normal(Vector3.UP)
			var c: Vector2 = town.spot(cell) / 600.0
			for i in 64:
				for p in [Vector2.ZERO, Vector2.from_angle(TAU * i / 64.0), Vector2.from_angle(TAU * (i + 1) / 64.0)]:
					tool.set_uv(c + p * 0.385 * town._side / 600.0)
					tool.add_vertex(Vector3(p.x * r, 0, p.y * r))
			var top := _paint(Color.WHITE, 1.0)
			top.albedo_texture = face
			top.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			top.cull_mode = BaseMaterial3D.CULL_DISABLED
			_mesh(tool.commit(), at + Vector3(0, 0.0615, 0), top)


func _trams() -> void:
	for k in level["answer"].size():
		if level["answer"][k].size() < 4:
			continue
		var way := town._way(k, 0)
		var at := Town._length(way) * (0.34 + 0.32 * fmod(k * 0.618, 1.0))
		for car in 2:
			_car(way, at - car * town._side * 0.50, k)


func _car(way: PackedVector2Array, at: float, k: int) -> void:
	var nose := Town._point(way, at + town._side * 0.2)
	var tail := Town._point(way, maxf(0.0, at - town._side * 0.2))
	var along := (nose - tail).angle()
	var middle := _place((nose + tail) * 0.5)
	var long := u * 0.45
	var wide := u * 0.25
	var parts := [[Vector3(long, 0.055, wide), 0.05, P.line(k).lightened(0.04)], [Vector3(long * 0.98, 0.075, wide * 0.98), 0.112, Color("#FFFDF6")],
		[Vector3(long * 1.005, 0.042, wide * 1.005), 0.118, Color("#2A4350")], [Vector3(long * 0.9, 0.018, wide * 0.8), 0.158, Color("#D9DEDC")]]
	for part in parts:
		var box := BoxMesh.new()
		box.size = part[0]
		_mesh(box, middle + Vector3(0, part[1], 0), _paint(part[2], 0.35), -along)
	for side in 4:  # white posts between the windows
		for z in [-0.506, 0.506]:
			var post := BoxMesh.new()
			post.size = Vector3(long * 0.05, 0.044, 0.004)
			var offset := Vector3((side - 1.5) * long * 0.26, 0.118, z * wide).rotated(Vector3.UP, -along)
			_mesh(post, middle + offset, _paint(Color("#FFFDF6")), -along)
