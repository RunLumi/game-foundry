extends SceneTree
## Store art from a real board: its cages as slabs of clay and glazed tile, lit by the fire.
## Run windowed: Godot --rendering-method forward_plus --path games/cage-hearth
##   --script res://dev/render_art.gd -- <icon|header|search|feature> <out.png> <w> <h>
const Boards = preload("res://scripts/boards.gd")
const Rules = preload("res://scripts/rules.gd")
const Kiln = preload("res://scripts/kiln.gd")
const Look = preload("res://scripts/fonts.gd")
const P = preload("res://scripts/palette.gd")
const TEX := 2800

var world: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var shot := a[0]
	var index: int = {"icon": 0}.get(shot, 249)
	var level := Boards.make(index)
	var answer := Boards.solution(index)
	var n := int(level["size"])
	var clay: Array = [0] if shot == "icon" else [2, 9, 12]
	var entries: Array = answer.duplicate()
	for i in clay:
		for cell in level["cages"][i]["cells"]:
			entries[cell] = 0
	# the faces: the game's own drawing of this board, large
	var flat := SubViewport.new()
	flat.size = Vector2i(TEX, TEX)
	flat.size_2d_override = Vector2i(560, 560)
	flat.size_2d_override_stretch = true
	flat.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(flat)
	var kiln := Kiln.new()
	kiln.still = true
	kiln.solved = true
	kiln.font = Look.figures()
	kiln.size = Vector2(560, 560)
	flat.add_child(kiln)
	kiln.open(level, entries, Rules.blank(level))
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
	_bed(n)
	for cell in n * n:
		_slab(cell, kiln, face, n)
	match shot:
		"icon":
			_camera(Vector3(-1.0, 6.4, 2.7), Vector3(0, 0, 0.12), 37.0)
		"header":
			_camera(Vector3(-0.9, 5.4, 5.2), Vector3(0.0, 0, 0.12), 33.0)
		"search":
			_camera(Vector3(0.9, 5.4, 3.9), Vector3(0, 0, 0.1), 38.0)
		_:
			_camera(Vector3(-2.35, 5.3, 4.0), Vector3(-1.85, 0, 0.12), 39.0)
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
	env.background_color = Color("#2A130B")
	var sky := Sky.new()
	var paint := ProceduralSkyMaterial.new()
	paint.sky_top_color = Color("#C9A27C")
	paint.sky_energy_multiplier = 0.7
	paint.sky_horizon_color = Color("#E08A4A")
	paint.ground_horizon_color = Color("#A8431E")
	paint.ground_bottom_color = Color("#3A160B")
	sky.sky_material = paint
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.32
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.92
	env.tonemap_white = 1.6
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.22
	env.adjustment_contrast = 1.06
	env.ssao_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.glow_hdr_threshold = 1.2
	var e := WorldEnvironment.new()
	e.environment = env
	world.add_child(e)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#FFF0DA")
	sun.light_energy = 1.0
	sun.light_angular_distance = 3.0
	sun.shadow_enabled = true
	world.add_child(sun)
	sun.look_at_from_position(Vector3(-5, 7, -3), Vector3.ZERO)
	var fire := OmniLight3D.new()
	fire.light_color = Color("#FF7A2E")
	fire.light_energy = 5.0
	fire.omni_range = 11.0
	fire.light_specular = 0.15
	fire.position = Vector3(4.6, 2.2, -4.2)
	world.add_child(fire)


## Dark grout with embers below, and the stove around it.
func _bed(n: int) -> void:
	var grout := StandardMaterial3D.new()
	grout.albedo_color = Color("#24120C")
	grout.roughness = 0.95
	grout.emission_enabled = true
	grout.emission = Color("#C8410F")
	grout.emission_energy_multiplier = 0.06
	_box(Vector3(4.16, 0.2, 4.16), Vector3(0, -0.1, 0), grout)
	var stove := StandardMaterial3D.new()
	stove.albedo_color = Color("#4A1A10")
	stove.roughness = 0.6
	_box(Vector3(60, 0.2, 60), Vector3(0, -0.3, 0), stove)


func _box(size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.position = at
	world.add_child(m)


## One square of a cage: sides in its color, on top the face from the game.
func _slab(cell: int, kiln: Kiln, face: Texture2D, n: int) -> void:
	var u := 4.0 / n
	var cage := kiln.cage_at(cell)
	var fired: bool = kiln.is_fired(cage)
	var tall := 0.17 if fired else 0.11
	var middle := Vector3((cell % n + 0.5) * u - 2.0, 0, (cell / n + 0.5) * u - 2.0)
	var gap := u * 0.045
	var around := Kiln._around(cell, n)
	var from := Vector2(-u * 0.5, -u * 0.5)
	var to := Vector2(u * 0.5, u * 0.5)
	if around[0] < 0 or kiln.cage_at(around[0]) != cage: from.y += gap
	if around[1] < 0 or kiln.cage_at(around[1]) != cage: to.x -= gap
	if around[2] < 0 or kiln.cage_at(around[2]) != cage: to.y -= gap
	if around[3] < 0 or kiln.cage_at(around[3]) != cage: from.x += gap
	var body := StandardMaterial3D.new()
	body.albedo_color = (P.GLAZES[kiln._glaze[cage]] if fired else P.CLAY[cage % 2]).darkened(0.12)
	body.roughness = 0.2 if fired else 0.95
	var size := to - from
	_box(Vector3(size.x, tall, size.y), middle + Vector3((from.x + to.x) * 0.5, tall * 0.5, (from.y + to.y) * 0.5), body)
	var top := StandardMaterial3D.new()
	top.albedo_texture = face
	top.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	top.roughness = 0.16 if fired else 0.95
	top.metallic_specular = 0.45 if fired else 0.1
	top.clearcoat_enabled = fired
	top.clearcoat = 0.5
	top.clearcoat_roughness = 0.05
	var r := kiln.rect_of(cell)
	var a := (r.position + (from / u + Vector2(0.5, 0.5)) * r.size.x + Vector2(0.4, 0.4)) / 560.0
	var b := (r.position + (to / u + Vector2(0.5, 0.5)) * r.size.x - Vector2(0.4, 0.4)) / 560.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for corner in [[from.x, from.y, a.x, a.y], [to.x, from.y, b.x, a.y], [to.x, to.y, b.x, b.y], [from.x, from.y, a.x, a.y], [to.x, to.y, b.x, b.y], [from.x, to.y, a.x, b.y]]:
		tool.set_uv(Vector2(corner[2], corner[3]))
		tool.add_vertex(middle + Vector3(corner[0], tall + 0.002, corner[1]))
	var m := MeshInstance3D.new()
	m.mesh = tool.commit()
	m.material_override = top
	world.add_child(m)
