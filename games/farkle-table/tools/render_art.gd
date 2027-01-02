extends SceneTree
## Renders Farkle Table's art from its own 3D dice. Run windowed:
##   Godot --rendering-method forward_plus --path games/farkle-table --script res://tools/render_art.gd
##     -- dice <out.png>                     the sheet the game draws: 6 faces at rest, then 12 rolling
##     -- <header|search|feature> <out.png> <w> <h>
const Model = preload("res://tools/dice_model.gd")
const CELL := 224
const FELT := Color("#1F4A3A")
const WALNUT := Color("#5B3B26")
const BRASS := Color("#D8B26A")
var world: Node3D
var vp: SubViewport


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	vp = SubViewport.new()
	vp.msaa_3d = Viewport.MSAA_8X
	vp.own_world_3d = true
	vp.positional_shadow_atlas_size = 8192
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	world = Node3D.new()
	vp.add_child(world)
	if a[0] == "dice":
		await _dice(a[1])
	else:
		vp.size = Vector2i(int(a[2]), int(a[3]))
		_scene(a[0])
		var image := await _shot(24)
		image.convert(Image.FORMAT_RGB8)
		image.save_png(a[1])
	quit()


func _shot(frames: int) -> Image:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()


func _light(energy: float, angles: Vector3, color: Color, shadow: bool) -> void:
	var sun := DirectionalLight3D.new()
	sun.light_energy = energy
	sun.light_color = color
	sun.rotation_degrees = angles
	sun.shadow_enabled = shadow
	sun.light_angular_distance = 3.0
	world.add_child(sun)


func _air(ambient: Color, energy: float, background: Color, clear: bool) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = background
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient
	env.ambient_light_energy = energy
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR if clear else Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = not clear
	env.ssao_radius = 0.5
	env.ssao_intensity = 2.5
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)


func _camera(eye: Vector3, at: Vector3, fov: float) -> void:
	var c := Camera3D.new()
	c.fov = fov
	c.position = eye
	world.add_child(c)
	c.look_at(at, Vector3.FORWARD if absf(eye.x - at.x) < 0.01 and absf(eye.z - at.z) < 0.01 else Vector3.UP)


func _dice(out: String) -> void:
	vp.transparent_bg = true
	vp.size = Vector2i(CELL * 2, CELL * 2)
	_air(Color("#DCE6DF"), 0.52, Color(0, 0, 0, 0), true)
	_light(0.75, Vector3(-58, -32, 0), Color("#FFF1D6"), false)
	_light(0.18, Vector3(-30, 130, 0), Color("#CFE4FF"), false)
	_camera(Vector3(0, 6.2, 1.75), Vector3(0, 0, 0.02), 13.6)
	var sheet := Image.create(CELL * 6, CELL * 3, false, Image.FORMAT_RGBA8)
	for k in 18:
		var d := Model.die(k % 6 + 1)
		if k >= 6:
			var t := (k - 6) / 12.0
			d.basis = Basis(Vector3(0.8, 0.25, 0.55).normalized(), t * TAU + 0.5) * Basis(Vector3.UP, t * 4.0)
			d.scale = Vector3.ONE * 0.9
		world.add_child(d)
		var image := await _shot(5)
		image.convert(Image.FORMAT_RGBA8)
		image.resize(CELL, CELL, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(image, Rect2i(0, 0, CELL, CELL), Vector2i(k % 6 * CELL, k / 6 * CELL))
		world.remove_child(d)
		d.queue_free()
	sheet.save_png(out)


## One table for all store pictures: felt under a lamp, the score sheet with a pencil, a walnut tray, and
## dice, two of them still in the air. Each kind has its own camera and its own dice.
const SHOTS := {
	"header": {"fov": 23.0, "eye": Vector3(0.0, 7.9, 7.7), "at": Vector3(0.0, 0.15, -0.12), "sheet": Vector3(-5.2, 0.02, -0.4), "sheet_turn": 0.20, "tray": Vector3(5.3, 0.0, -0.5), "tray_turn": -0.16,
		"dice": [[1, -1.35, 0.55, 0.35], [1, 0.05, 0.9, -0.28], [1, 1.4, 0.5, 0.15], [5, -0.75, -0.95, -0.5], [5, 2.55, -0.65, 0.6]], "air": [[0.85, 1.5, -1.15, 1.9], [-2.75, 1.0, -0.35, 4.4]]},
	"search": {"fov": 30.0, "eye": Vector3(0.3, 7.8, 5.9), "at": Vector3(0.0, 0.1, 0.22), "sheet": Vector3(-2.35, 0.02, -0.5), "sheet_turn": 0.17, "tray": Vector3(5.6, 0.0, -1.6), "tray_turn": -0.2,
		"dice": [[1, 0.2, 0.75, 0.3], [1, 1.5, 0.95, -0.25], [1, 1.0, -0.45, 0.12], [5, 2.55, 0.05, 0.5], [5, -0.15, 1.95, -0.4]], "air": [[2.15, 1.35, -1.2, 1.9]]},
	"feature": {"fov": 25.0, "eye": Vector3(0.2, 7.2, 7.4), "at": Vector3(0.1, 0.15, 0.2), "sheet": Vector3(-3.1, 0.02, -0.3), "sheet_turn": 0.18, "tray": Vector3(4.9, 0.0, -0.8), "tray_turn": -0.18,
		"dice": [[1, -0.5, 0.75, 0.3], [1, 0.75, 0.95, -0.25], [1, 1.9, 0.5, 0.12], [5, 0.25, -0.5, 0.5], [5, 2.7, -0.55, -0.4]], "air": [[1.45, 1.35, -1.15, 1.9]]},
}


func _scene(kind: String) -> void:
	var shot: Dictionary = SHOTS[kind]
	_air(Color("#9DB8AC"), 0.24, Color("#0B1B14"), false)
	var lamp := SpotLight3D.new()
	lamp.light_color = Color("#FFDDA8")
	lamp.light_energy = 6.2
	lamp.spot_range = 22.0
	lamp.spot_angle = 40.0
	lamp.spot_attenuation = 0.8
	lamp.spot_angle_attenuation = 0.9
	lamp.shadow_enabled = true
	lamp.light_size = 0.35
	lamp.shadow_blur = 1.6
	lamp.position = Vector3(-3.2, 9.0, 1.5)
	world.add_child(lamp)
	lamp.look_at(Vector3(0.3, 0, 0))
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
	var fill := OmniLight3D.new()
	fill.light_color = Color("#A9CDE0")
	fill.light_energy = 0.7
	fill.omni_range = 16.0
	fill.position = Vector3(6, 4.5, 5)
	world.add_child(fill)
	_felt()
	_sheet(shot["sheet"], shot["sheet_turn"])
	_tray(shot["tray"], shot["tray_turn"])
	for d in shot["dice"]:
		var die := Model.die(d[0], d[3])
		die.position = Vector3(d[1], 0.5, d[2])
		world.add_child(die)
	for d in shot["air"]:
		var die := Model.die(1)
		die.basis = Basis(Vector3(0.8, 0.25, 0.55).normalized(), d[3]) * Basis(Vector3.UP, d[3] * 0.7)
		die.position = Vector3(d[0], d[1] + 0.25, d[2])
		world.add_child(die)
	_camera(shot["eye"], shot["at"], shot["fov"])


func _solid(mesh: Mesh, color: Color, rough: float, at: Vector3, parent: Node3D, metal: float = 0.0) -> MeshInstance3D:
	var stuff := StandardMaterial3D.new()
	stuff.albedo_color = color
	stuff.roughness = rough
	stuff.metallic = metal
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = stuff
	node.position = at
	parent.add_child(node)
	return node


func _felt() -> void:
	var fluff := FastNoiseLite.new()
	fluff.frequency = 0.35
	fluff.fractal_octaves = 4
	var bumps := NoiseTexture2D.new()
	bumps.noise = fluff
	bumps.width = 1024
	bumps.height = 1024
	bumps.seamless = true
	bumps.as_normal_map = true
	bumps.bump_strength = 3.0
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 40)
	var cloth := _solid(plane, Color("#1C4A39"), 1.0, Vector3.ZERO, world)
	var stuff: StandardMaterial3D = cloth.material_override
	stuff.normal_enabled = true
	stuff.normal_texture = bumps
	stuff.normal_scale = 0.9
	stuff.uv1_scale = Vector3(26, 17, 1)
	stuff.rim_enabled = true
	stuff.rim = 0.35
	stuff.rim_tint = 0.8


## The game's own score sheet on a pad of pages.
func _sheet(at: Vector3, turn: float) -> void:
	var holder := Node3D.new()
	holder.position = at
	holder.rotation.y = turn
	world.add_child(holder)
	var Paper := load("res://scripts/paper.gd")
	var Pad := load("res://scripts/pad.gd")
	var R := load("res://scripts/rules.gd")
	var Look := load("res://scripts/kit/skin.gd")
	var P := load("res://scripts/palette.gd")
	var pad: RefCounted = Pad.new()
	pad.start(R.preset("table"), ["Rosa", "Tom", "Ines"])
	for t in [450, 0, 1000, 650, 1150, 0, 350, 800, 1500, 0, 600, 400, 2100, 950, 0, 300]:
		if t > 0:
			pad.type_points(t)
			pad.bank()
		else:
			pad.farkle()
	var page := SubViewport.new()
	page.size = Vector2i(1320, 1360)
	page.size_2d_override = Vector2i(330, 340)
	page.size_2d_override_stretch = true
	page.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(page)
	var paper: Control = Paper.new()
	paper.setup(Look.font(P.FONT_UI, 650), Look.font(P.FONT_DISPLAY, 700, {}, {"lnum": 1, "tnum": 1}))
	page.add_child(paper)
	paper.refresh(pad, ["Rosa", "Tom", "Ines"], 9)
	paper.size = Vector2(330, 340)
	var size := Vector2(3.3, 3.4)
	for k in 5:
		var leaf := BoxMesh.new()
		leaf.size = Vector3(size.x, 0.02, size.y)
		_solid(leaf, Color("#F3EAD0").darkened(0.05 * (k % 2)), 0.9, Vector3(0.012 * (k % 3), 0.01 + k * 0.024, 0.01 * (k % 2)), holder)
	var top := PlaneMesh.new()
	top.size = size
	var face := _solid(top, Color.WHITE, 0.85, Vector3(0, 0.125, 0), holder)
	(face.material_override as StandardMaterial3D).albedo_texture = page.get_texture()
	(face.material_override as StandardMaterial3D).texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var pencil := Node3D.new()
	pencil.position = Vector3(0.72, 0.21, 1.12)
	pencil.rotation = Vector3(0, 0.62, 0)
	holder.add_child(pencil)
	for part in [[0.0, 2.5, 0.085, 0.085, Color("#A3261A"), 0.35, 0.0], [-0.19, 0.38, 0.085, 0.018, Color("#E3BE8A"), 0.8, 0.0], [-0.36, 0.08, 0.02, 0.003, Color("#26282A"), 0.5, 0.0], [2.5, 0.16, 0.09, 0.09, Color("#D8B26A"), 0.3, 0.9], [2.66, 0.16, 0.08, 0.08, Color("#D98C7E"), 0.9, 0.0]]:
		var tube := CylinderMesh.new()
		tube.height = part[1]
		tube.bottom_radius = part[3] if part[0] < 0.0 else part[2]
		tube.top_radius = part[2] if part[0] < 0.0 else part[3]
		tube.radial_segments = 6 if part[0] <= 0.0 and part[1] > 1.0 else 32
		var x: float = part[0] + (part[1] / 2.0 if part[0] >= 0.0 else 0.0)
		_solid(tube, part[4], part[5], Vector3(x, 0, 0), pencil, part[6]).rotation.z = -PI / 2.0


func _tray(at: Vector3, turn: float) -> void:
	var holder := Node3D.new()
	holder.position = at
	holder.rotation.y = turn
	world.add_child(holder)
	var wood := Color("#6A4329")
	for part in [[Vector3(3.6, 0.12, 2.4), Vector3(0, 0.06, 0), wood.darkened(0.25)], [Vector3(3.8, 0.62, 0.2), Vector3(0, 0.31, -1.2), wood], [Vector3(3.8, 0.62, 0.2), Vector3(0, 0.31, 1.2), wood],
			[Vector3(0.2, 0.62, 2.6), Vector3(-1.85, 0.31, 0), wood], [Vector3(0.2, 0.62, 2.6), Vector3(1.85, 0.31, 0), wood]]:
		var b := BoxMesh.new()
		b.size = part[0]
		_solid(b, part[2], 0.42, part[1], holder)
	var k := 0
	for v in [4, 4, 4]:
		var die := Model.die(v, 0.12 - k * 0.14)
		die.position = Vector3(-1.1 + k * 1.1, 0.62, 0.1 * (k % 2))
		holder.add_child(die)
		k += 1
