extends SceneTree
## Store art from the game's own murals: every square a dab of thick oil paint, in a wooden frame under a
## gallery lamp. In the middle picture the colors are just running in over the coral underpainting.
## Run windowed: Godot --rendering-method forward_plus --path games/nonogram-canvas
##   --script res://tools/render_art.gd -- <header|search|feature> <out.png> <w> <h>
const Boards = preload("res://scripts/boards.gd")
const P = preload("res://scripts/palette.gd")
const U := 0.1  # one square
const SHOTS := {
	"header": {"fov": 26.0, "eye": Vector3(0.0, 0.05, 10.6), "at": Vector3(0.0, 0.0, 0.0)},
	"search": {"fov": 27.0, "eye": Vector3(1.1, -1.5, 5.9), "at": Vector3(-0.1, 0.12, 0.0)},
	"feature": {"fov": 27.0, "eye": Vector3(0.0, 0.0, 8.6), "at": Vector3(0.0, 0.0, 0.0)},
}

var world: Node3D
var dab: ArrayMesh


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var vp := SubViewport.new()
	vp.size = Vector2i(int(a[2]), int(a[3]))
	vp.msaa_3d = Viewport.MSAA_8X
	vp.positional_shadow_atlas_size = 8192
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	world = Node3D.new()
	vp.add_child(world)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
	dab = _dab()
	_room()
	match a[0]:
		"search":
			_painting(2, Vector3(0, 0, 0), 0.0, 0.70)
			_brush(Vector3(-0.72, -0.62, 0.05), Vector3(-0.55, -0.45, 0.62))
		_:
			_painting(4, Vector3(-4.05, 0.0, 0), 0.0, 2.0)
			_painting(2, Vector3(0.0, 0.0, 0), 0.0, 0.70)
			_painting(3, Vector3(4.05, 0.0, 0), 0.0, 2.0)
			_brush(Vector3(-0.72, -0.62, 0.05), Vector3(-0.5, -0.62, 0.8))
	var camera := Camera3D.new()
	var shot: Dictionary = SHOTS[a[0]]
	camera.fov = shot["fov"]
	camera.position = shot["eye"]
	world.add_child(camera)
	camera.look_at(shot["at"])
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := vp.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.save_png(a[1])
	quit()


## A pillow of paint that fills its square, with the ridges of a brush.
func _dab() -> ArrayMesh:
	const N := 14
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var high := func(i: int, j: int) -> Vector3:
		var x := (i / float(N) - 0.5) * 2.0
		var y := (j / float(N) - 0.5) * 2.0
		var rim := (1.0 - pow(absf(x), 7.0)) * (1.0 - pow(absf(y), 7.0))
		return Vector3(x * 0.5, y * 0.5, rim * (0.20 + 0.035 * sin(y * 9.0 + x * 0.8)))
	for i in N:
		for j in N:
			for c in [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]:
				st.add_vertex(high.call(i + c[0], j + c[1]))
	st.index()
	st.generate_normals()
	return st.commit()


## One mural, 30 by 40 squares. `turned` is how far the colors have run from the upper right corner.
func _painting(mural: int, at: Vector3, tilt: float, turned: float) -> void:
	var holder := Node3D.new()
	holder.position = at
	holder.rotation.y = tilt
	world.add_child(holder)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = dab
	var spots := []
	for y in 40:
		for x in 30:
			var index := Boards.mural_first(mural) + y / 10 * 3 + x / 10
			var board := Boards.make(index)
			var cell := y % 10 * 10 + x % 10
			var way := (Vector2(x - 27, y - 5) / 42.0).length() + 0.035 * sin(x * 1.7 + y * 2.3) + 0.03 * sin(y * 0.9 - x * 0.4)
			if way < turned:
				spots.append([x, y, board["paint"][cell], 1.0])
			elif board["answer"][cell] == 1:
				spots.append([x, y, P.DAB.lightened(0.04), 0.8])
	many.instance_count = spots.size()
	for i in spots.size():
		var s: Array = spots[i]
		var wild := fmod(sin(s[0] * 12.99 + s[1] * 78.23) * 43758.5, 1.0)
		var basis := Basis(Vector3.BACK, wild * 0.05).scaled(Vector3(U * 1.0, U * 1.0, U * s[3] * (1.0 + 0.35 * wild)))
		many.set_instance_transform(i, Transform3D(basis, _spot(s[0], s[1])))
		many.set_instance_color(i, (s[2] as Color).lightened(maxf(0.0, wild) * 0.05).darkened(maxf(0.0, -wild) * 0.05).srgb_to_linear())
	var paint := MultiMeshInstance3D.new()
	paint.multimesh = many
	var oil := StandardMaterial3D.new()
	oil.vertex_color_use_as_albedo = true
	oil.roughness = 0.34
	oil.metallic_specular = 0.45
	paint.material_override = oil
	holder.add_child(paint)
	_box(holder, Vector3(3.0, 4.0, 0.06), Vector3(0, 0, -0.03), P.CANVAS, 0.95)
	for k in range(0, 31, 1):
		_box(holder, Vector3(0.012 if k % 5 == 0 else 0.005, 4.0, 0.004), Vector3(-1.5 + k * U, 0, 0.002), P.RULE if k % 5 == 0 else P.WEAVE, 1.0)
	for k in range(0, 41, 1):
		_box(holder, Vector3(3.0, 0.012 if k % 5 == 0 else 0.005, 0.004), Vector3(0, -2.0 + k * U, 0.002), P.RULE if k % 5 == 0 else P.WEAVE, 1.0)
	for side in [[Vector3(3.42, 0.21, 0.22), Vector3(0, 2.105, 0.04)], [Vector3(3.42, 0.21, 0.22), Vector3(0, -2.105, 0.04)],
			[Vector3(0.21, 4.0, 0.22), Vector3(1.605, 0, 0.04)], [Vector3(0.21, 4.0, 0.22), Vector3(-1.605, 0, 0.04)]]:
		_box(holder, side[0], side[1], Color("#A9713B"), 0.45, 0.03)
		var inner: Vector3 = side[0]
		_box(holder, Vector3(inner.x - (0.12 if inner.x < 1.0 else 0.16), inner.y - (0.12 if inner.y < 1.0 else 0.0), 0.05), side[1] + Vector3(0, 0, 0.115), Color("#D39A58"), 0.35, 0.02)


func _spot(x: int, y: int) -> Vector3:
	return Vector3(-1.5 + (x + 0.5) * U, 2.0 - (y + 0.5) * U, 0.004)


func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color, rough: float, _round: float = 0.0) -> void:
	var box := BoxMesh.new()
	box.size = size
	var stuff := StandardMaterial3D.new()
	stuff.albedo_color = color
	stuff.roughness = rough
	box.material = stuff
	var node := MeshInstance3D.new()
	node.mesh = box
	node.position = at
	parent.add_child(node)


func _brush(tip: Vector3, along: Vector3) -> void:
	var holder := Node3D.new()
	world.add_child(holder)
	holder.position = tip
	holder.quaternion = Quaternion(Vector3.UP, along.normalized())
	for part in [[0.0, 0.10, 0.045, 0.085, P.DAB_DARK, 0.45, 0.0], [0.10, 0.26, 0.085, 0.088, Color("#6B4A2E"), 0.8, 0.0], [0.34, 0.34, 0.095, 0.078, Color("#C9CED2"), 0.28, 0.85],
			[0.67, 0.03, 0.09, 0.09, Color("#9AA2A8"), 0.28, 0.85], [0.70, 0.55, 0.078, 0.105, Color("#274F7A"), 0.2, 0.0], [1.25, 1.9, 0.105, 0.03, Color("#274F7A"), 0.2, 0.0]]:
		var mesh := CylinderMesh.new()
		mesh.height = part[1]
		mesh.bottom_radius = part[2]
		mesh.top_radius = part[3]
		mesh.radial_segments = 48
		var stuff := StandardMaterial3D.new()
		stuff.albedo_color = part[4]
		stuff.roughness = part[5]
		stuff.metallic = part[6]
		mesh.material = stuff
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.position.y = part[0] + part[1] * 0.5
		holder.add_child(node)


func _room() -> void:
	_box(world, Vector3(40, 24, 0.1), Vector3(0, 0, -0.14), P.WALL, 0.95)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = P.WALL_LOW
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#B9C6D2")
	env.ambient_light_energy = 0.34
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.ssao_radius = 0.12
	env.ssao_intensity = 2.0
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	for lamp in [[-4.05, 1.25], [0.0, 1.9], [4.05, 1.25]]:
		var spot := SpotLight3D.new()
		spot.light_color = Color("#FFE2B8")
		spot.light_energy = 4.6 * lamp[1]
		spot.spot_range = 14.0
		spot.spot_angle = 33.0
		spot.spot_attenuation = 0.9
		spot.spot_angle_attenuation = 0.8
		spot.shadow_enabled = true
		spot.light_size = 0.12
		spot.shadow_blur = 1.4
		spot.position = Vector3(lamp[0] - 1.2, 5.2, 4.4)
		world.add_child(spot)
		spot.look_at(Vector3(lamp[0], -0.1, 0))
