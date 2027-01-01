extends SceneTree
## Renders the pictures of the game from solids.gd. Run windowed:
##   Godot --rendering-method forward_plus --path games/box-forecast --script res://dev/render_art.gd -- <shot> <out.png> [w h]
## Shots: plates, dice (sheets for the app, clear background), icon, icon_fg, icon_bg, header, search, play.

const Solids = preload("res://dev/solids.gd")
const CELL := Vector2i(200, 270)
const DIE := 220

var vp: SubViewport
var world: Node3D
var font: Font
var scenes: RefCounted


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var f := FontVariation.new()
	f.base_font = load("res://fonts/Bitter-Variable.ttf")
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 850}
	font = f
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
	match a[0]:
		"plates":
			await _plates(a[1])
		"dice":
			await _dice(a[1])
		_:
			scenes = load("res://dev/scenes.gd").new()
			scenes.shoot(self, a)
			return
	quit()


func stage(dims: Vector2i, clear: bool) -> void:
	vp = SubViewport.new()
	vp.size = dims
	vp.msaa_3d = Viewport.MSAA_8X
	vp.transparent_bg = clear
	vp.positional_shadow_atlas_size = 8192
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	world = Node3D.new()
	vp.add_child(world)


func light(energy: float, angle: Vector3, ambient: float = 0.55, background: Color = Color("#5E8A9C"), ssao: bool = true) -> Environment:
	var env := Environment.new()
	var sky_look := ProceduralSkyMaterial.new()
	sky_look.sky_top_color = Color("#FFF6E4")
	sky_look.sky_horizon_color = Color("#9FC3D6")
	sky_look.ground_horizon_color = Color("#9FB9C6")
	sky_look.ground_bottom_color = Color("#7C5A48")
	var sky := Sky.new()
	sky.sky_material = sky_look
	env.background_mode = Environment.BG_COLOR
	env.background_color = background
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#DCE6EC")
	env.ambient_light_energy = ambient
	env.ssao_enabled = ssao
	env.ssao_radius = 0.4
	env.ssao_intensity = 2.2
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#FFEBCB")
	sun.light_energy = energy
	sun.light_angular_distance = 2.5
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	sun.rotation_degrees = angle
	world.add_child(sun)
	return env


func camera(at: Vector3, to: Vector3, fov: float, tall: float = 0.0) -> Camera3D:
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.look_at_from_position(at, to)
	if tall > 0.0:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = tall
	else:
		cam.fov = fov
	cam.current = true
	return cam


func picture() -> Image:
	for i in 10:
		await process_frame
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()


## Columns 1 to 12; rows: standing, chosen, falling (two pictures), down.
func _plates(out: String) -> void:
	stage(Vector2i(CELL.x * 12, CELL.y * 5) * 2, true)
	light(1.25, Vector3(-38, 32, 0), 0.62, Color.BLACK, false)
	var tall := 5.0 * 1.35
	var step_x := 1.0
	# The camera looks down at 28 degrees; each row is a shelf of its own, so that nothing covers the next one.
	var pitch := deg_to_rad(28.0)
	var up := Vector3(0, cos(pitch), -sin(pitch))
	for n in range(1, 13):
		for row in 5:
			var p := Solids.plate(str(n), Solids.YELLOW if row == 1 else Solids.CREAM, Solids.NAVY, font)
			world.add_child(p)
			var foot := [-0.60, -0.50, -0.60, -0.60, -0.56][row] as float
			p.position = Vector3((n - 6.5) * step_x, 0, 0) + up * ((2 - row) * 1.35 + foot)
			p.rotation_degrees.x = [-9.0, -2.0, -42.0, -68.0, -89.0][row]
	var back := Vector3(0, sin(pitch), cos(pitch))
	camera(back * 12.0, Vector3.ZERO, 0.0, tall)
	var img: Image = await picture()
	img.resize(CELL.x * 12, CELL.y * 5, Image.INTERPOLATE_LANCZOS)
	img.save_png(out)
	print("saved ", out)


## Row 1: sides 1 to 6, turned a little. Row 2: the same, turned the other way. Row 3: tumbling.
func _dice(out: String) -> void:
	stage(Vector2i(DIE * 6, DIE * 3) * 2, true)
	light(1.25, Vector3(-52, 30, 0), 0.62, Color.BLACK, false)
	var pitch := deg_to_rad(62.0)
	var up := Vector3(0, cos(pitch), -sin(pitch))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for row in 3:
		for k in 6:
			var d := Solids.die()
			world.add_child(d)
			d.position = Vector3((k - 2.5) * 1.62, 0, 0) + up * ((1 - row) * 1.62)
			d.basis = Basis(Vector3.UP, deg_to_rad([14.0, -19.0, 0.0][row])) * Solids.show(k + 1)
			if row == 2:
				d.basis = Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))
	camera(Vector3(0, sin(pitch), cos(pitch)) * 12.0, Vector3.ZERO, 0.0, 1.62 * 3.0)
	var img: Image = await picture()
	img.resize(DIE * 6, DIE * 3, Image.INTERPOLATE_LANCZOS)
	img.save_png(out)
	print("saved ", out)
