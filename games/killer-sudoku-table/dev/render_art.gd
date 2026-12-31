extends SceneTree
## Store art, rendered from a real Expert board: its cages, the game's veneers, its numbers.
## Run windowed: Godot --rendering-method forward_plus --path games/killer-sudoku-table
##   --script res://dev/render_art.gd -- <icon|icon_bg|header|search|play> <out.png> <w> <h>
const R = preload("res://scripts/rules.gd")
const M = preload("res://scripts/modes.gd")
const Wood = preload("res://scripts/wood.gd")
const H := 0.34
const GAP := 0.022
const BEVEL := 0.035

var world: Node3D
var p: Dictionary
var cuts: Array


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var shot := a[0]
	var vp := SubViewport.new()
	vp.size = Vector2i(int(a[2]), int(a[3]))
	vp.msaa_3d = Viewport.MSAA_4X
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	vp.positional_shadow_atlas_size = 8192
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	world = Node3D.new()
	vp.add_child(world)
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
	p = M.puzzle("expert", 41)
	cuts = Wood.cut(p)
	_light(shot)
	_bench()
	match shot:
		"header":
			_header()
		"search":
			_table(range(R.cage_count(p)), {}, 46)
			_camera(Vector3(0, 17.2, 4.6), Vector3(0, 0, 0.12), 40.0)
		"play":
			_table(range(R.cage_count(p)), {}, 46)
			_camera(Vector3(-5.2, 7.6, 7.6), Vector3(-3.1, 0, 0.9), 42.0)
		_:
			_icon()
	for i in 12:
		await process_frame
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(a[1])
	print("saved ", a[1])
	quit()


func _light(shot: String) -> void:
	var env := Environment.new()
	var sky_look := ProceduralSkyMaterial.new()
	sky_look.sky_top_color = Color("#F4F1E8")
	sky_look.sky_horizon_color = Color("#A9C6D2")
	sky_look.ground_horizon_color = Color("#A9C6D2")
	sky_look.ground_bottom_color = Color("#6D93A3")
	var sky := Sky.new()
	sky.sky_material = sky_look
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#5E8A9C")
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#D5E2E8")
	env.ambient_light_energy = 0.55
	env.ssao_enabled = true
	env.ssao_radius = 0.5
	env.ssao_intensity = 2.4
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.98
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.92
	env.adjustment_contrast = 1.02
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#FFE3B8")
	sun.light_energy = 1.2 if shot.begins_with("icon") else 1.45
	sun.light_angular_distance = 2.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	sun.rotation_degrees = Vector3(-34, 52, 0) if shot in ["header", "play"] else Vector3(-46, 40, 0)
	world.add_child(sun)


func _camera(at: Vector3, to: Vector3, fov: float) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = fov
	world.add_child(cam)
	cam.look_at_from_position(at, to)
	cam.current = true
	return cam


func _plain(color: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m


func _bench() -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(90, 90)
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.position.y = -0.35
	n.material_override = _plain(Color("#3F7288"), 0.95)
	world.add_child(n)


func _box(center: Vector3, size: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.position = center
	n.material_override = mat
	world.add_child(n)


## The table: chosen cages in place, brass strips, the frame, and some numbers in petrol ink.
func _table(cages: Array, lifted: Dictionary, numbers: int) -> void:
	var cells := R.cage_cells(p)
	for k in cages:
		var n := _piece(cells[k], cuts[k], k)
		world.add_child(n)
		if lifted.has(k):
			n.transform = lifted[k] * n.transform
	_box(Vector3(0, 0.02, 0), Vector3(9, 0.04, 9), _plain(Color("#2A190F"), 0.9))
	var brass := _plain(Color("#E0A53A"), 0.30, 0.7)
	brass.emission_enabled = true
	brass.emission = Color("#9A6A18")
	brass.emission_energy_multiplier = 0.42
	for at in [-1.5, 1.5]:
		_box(Vector3(at, H + 0.004, 0), Vector3(0.075, 0.03, 9), brass)
		_box(Vector3(0, H + 0.004, at), Vector3(9, 0.03, 0.075), brass)
	var walnut := StandardMaterial3D.new()
	walnut.albedo_color = Color("#5A4030")
	walnut.albedo_texture = load("res://assets/wood/walnut.webp")
	walnut.roughness = 0.42
	walnut.uv1_scale = Vector3(3, 0.6, 1)
	for s in [-1, 1]:
		_box(Vector3(s * 4.74, 0.12, 0), Vector3(0.44, 0.62, 9.92), walnut)
		_box(Vector3(0, 0.12, s * 4.74), Vector3(9.04, 0.62, 0.44), walnut)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var order := range(81)
	for j in range(80, 0, -1):
		var q := rng.randi_range(0, j)
		var t: int = order[j]
		order[j] = order[q]
		order[q] = t
	for c in order.slice(0, numbers):
		if not lifted.has(int(p["cage"][c])):
			_number(str(int(p["solution"][c])), _at(c) + Vector3(0.08, H + 0.006, 0.05), 0.56, Color("#0F3D5C"))
	for k in cells.size():
		if not lifted.has(k):
			_number(str(int(p["sums"][k])), _at(R.anchor(cells[k])) + Vector3(-0.27, H + 0.006, -0.31), 0.25, Color("#17120E"), true)


func _at(c: int) -> Vector3:
	return Vector3(R.col(c) - 4.0, 0, R.row(c) - 4.0)


func _number(text: String, at: Vector3, size: float, color: Color, small: bool = false) -> void:
	var l := Label3D.new()
	var f := FontVariation.new()
	f.base_font = load("res://fonts/Manrope-Variable.ttf" if small else "res://fonts/Literata-Variable.ttf")
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 800 if small else 700}
	l.font = f
	l.text = text
	l.font_size = 220
	l.pixel_size = size / 160.0
	l.modulate = color
	l.outline_size = 0
	l.shaded = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.rotation_degrees.x = -90
	l.position = at
	world.add_child(l)


## One cage as a solid piece of wood with a fine bevel along its outline.
func _piece(cells: Array, cut: Dictionary, k: int) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in cells:
		var o := _at(c)
		var out := []  # is each side an outer edge: west, east, north, south
		for d in [[0, -1], [0, 1], [-1, 0], [1, 0]]:
			var r: int = R.row(c) + d[0]
			var q: int = R.col(c) + d[1]
			out.append(not (r >= 0 and r < 9 and q >= 0 and q < 9 and (r * 9 + q) in cells))
		var i := GAP + BEVEL
		var x0 := o.x - 0.5 + (i if out[0] else 0.0)
		var x1 := o.x + 0.5 - (i if out[1] else 0.0)
		var z0 := o.z - 0.5 + (i if out[2] else 0.0)
		var z1 := o.z + 0.5 - (i if out[3] else 0.0)
		_quad(st, cut, [Vector3(x0, H, z0), Vector3(x1, H, z0), Vector3(x1, H, z1), Vector3(x0, H, z1)], Vector3.UP)
		for side in 4:
			if not out[side]:
				continue
			var e: Array = [[Vector3(x0, H, z1), Vector3(x0, H, z0)], [Vector3(x1, H, z0), Vector3(x1, H, z1)], [Vector3(x0, H, z0), Vector3(x1, H, z0)], [Vector3(x1, H, z1), Vector3(x0, H, z1)]][side]
			var push: Vector3 = [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][side]
			var along: Vector3 = (e[1] - e[0]).normalized()
			var low := push * BEVEL + Vector3.DOWN * BEVEL
			# At an outer corner the two bevels meet, so their lower edges run on to the corner.
			var ends: Array = [[3, 2], [2, 3], [0, 1], [1, 0]][side]
			var b0: Vector3 = e[0] + low - along * (BEVEL if out[ends[0]] else 0.0)
			var b1: Vector3 = e[1] + low + along * (BEVEL if out[ends[1]] else 0.0)
			_quad(st, cut, [e[1], e[0], b0, b1], (push + Vector3.UP).normalized())
			_quad(st, cut, [b1, b0, b0 + Vector3.DOWN * (H - BEVEL), b1 + Vector3.DOWN * (H - BEVEL)], push)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/wood/%s.webp" % ["maple", "ash", "cherry", "pear", "walnut"][cut["wood"]])
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.albedo_color = [Color("#F2E3C0"), Color("#EAD6A6"), Color("#D9A080"), Color("#DDA25C"), Color("#8E6A4C")][cut["wood"]]
	mat.roughness = 0.34 if k % 4 == 0 else 0.55
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	n.material_override = mat
	return n


func _quad(st: SurfaceTool, cut: Dictionary, v: Array, normal: Vector3) -> void:
	for idx in [0, 1, 2, 0, 2, 3]:
		var q: Vector3 = v[idx]
		var uv := Vector2(q.x + q.y, q.z + q.y * 0.5) / 8.0 + Vector2(cut["from"]) / 8.0
		st.set_normal(normal)
		st.set_uv(Vector2(uv.y, uv.x) if cut["across"] else uv)
		st.add_vertex(q)


## The last piece on its way into its place.
func _header() -> void:
	var cells := R.cage_cells(p)
	var pick := int(p["cage"][31])
	for k in cells.size():
		if cells[k].size() >= 4 and cells[k].any(func(c: int) -> bool: return c in [40, 41, 49]):
			pick = k
	cuts[pick]["wood"] = 2
	var mid := Vector3.ZERO
	for c in cells[pick]:
		mid += _at(c) / cells[pick].size()
	var turn := Transform3D(Basis.from_euler(Vector3(deg_to_rad(38), deg_to_rad(-14), deg_to_rad(12))), Vector3.ZERO)
	var lift := Transform3D(Basis.IDENTITY, mid + Vector3(0.05, 1.25, -0.1)) * turn * Transform3D(Basis.IDENTITY, -mid)
	_table(range(cells.size()), {pick: lift}, 40)
	var cam := _camera(mid + Vector3(-0.6, 4.5, 8.6), mid + Vector3(0, 0.62, -0.15), 34.0)
	var lens := CameraAttributesPractical.new()
	lens.dof_blur_far_enabled = true
	lens.dof_blur_far_distance = 11.5
	lens.dof_blur_far_transition = 4.0
	lens.dof_blur_near_enabled = true
	lens.dof_blur_near_distance = 6.8
	lens.dof_blur_near_transition = 2.5
	lens.dof_blur_amount = 0.07
	cam.attributes = lens


## Four pieces round one enamel tile, seen from above, with its number.
func _icon() -> void:
	var layout := [0, 0, 1, 2, 9, 1, 2, 3, 3]
	var woods := {0: 0, 1: 2, 2: 4, 3: 3}
	for g in 4:
		var cells: Array = []
		for i in 9:
			if layout[i] == g:
				cells.append((i / 3 + 3) * 9 + i % 3 + 3)
		world.add_child(_piece(cells, {"wood": woods[g], "across": g in [1, 2], "from": Vector2i(g * 3 + 1, g + 1)}, g))
	_box(Vector3(0, 0.02, 0), Vector3(9, 0.04, 9), _plain(Color("#1E120A"), 0.9))
	var brass := _plain(Color("#D99A2E"), 0.30, 0.7)
	brass.emission_enabled = true
	brass.emission = Color("#8A5C12")
	brass.emission_energy_multiplier = 0.45
	_box(Vector3(0, 0.2, 0), Vector3(0.98, 0.36, 0.98), brass)
	var enamel := _plain(Color("#06304C"), 0.35)
	enamel.metallic_specular = 0.25
	_box(Vector3(0, 0.23, 0), Vector3(0.87, 0.36, 0.87), enamel)
	if OS.get_cmdline_user_args()[0] == "icon":
		_number("9", Vector3(0, 0.425, -0.02), 0.60, Color("#FFF3D2"))
		_number("17", Vector3(-0.53, H + 0.006, -0.90), 0.46, Color("#17120E"), true)
	var cam := _camera(Vector3(0, 9, 0.001), Vector3.ZERO, 30.0)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.62
