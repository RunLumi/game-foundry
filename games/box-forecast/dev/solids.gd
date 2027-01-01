extends RefCounted
## The things of the game as solid bodies: enamel plates, dice, painted wood. Used by render_art.gd only; nothing here
## is part of the app.

const CREAM := Color("#FBF1D8")
const YELLOW := Color("#FFC21F")
const NAVY := Color("#12283F")
const RED := Color("#C8321F")


static func paint(color: Color, rough: float, coat: float = 0.0, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.metallic = metal
	if coat > 0.0:
		m.clearcoat_enabled = true
		m.clearcoat = coat
		m.clearcoat_roughness = 0.12
	return m


## Painted wood: brush marks and a little wear in the colour and the surface.
static func painted(color: Color, rough: float = 0.5) -> StandardMaterial3D:
	var m := paint(color, rough)
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.006
	n.fractal_octaves = 5
	var tex := NoiseTexture2D.new()
	tex.noise = n
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.80, 0.80, 0.80))
	ramp.set_color(1, Color(1.0, 1.0, 1.0))
	tex.color_ramp = ramp
	m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.10, 1.9, 1.9)
	var bump := NoiseTexture2D.new()
	bump.noise = n
	bump.width = 512
	bump.height = 512
	bump.seamless = true
	bump.as_normal_map = true
	bump.bump_strength = 3.0
	m.normal_enabled = true
	m.normal_texture = bump
	m.normal_scale = 0.35
	return m


static func node(mesh: Mesh, mat: Material, parent: Node3D, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = at
	parent.add_child(n)
	return n


## A box with rounded edges and corners, `r` the radius.
static func soft_box(dims: Vector3, r: float, steps: int = 7) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := dims / 2.0
	var ticks := func(half: float) -> Array:
		var out := []
		for i in steps + 1:
			out.append(-half + r * (1.0 - cos(PI / 2.0 * i / steps)))
		for i in range(steps, -1, -1):
			out.append(half - r * (1.0 - cos(PI / 2.0 * i / steps)))
		return out
	for axis in 3:
		var a := (axis + 1) % 3
		var b := (axis + 2) % 3
		var ta: Array = ticks.call(h[a])
		var tb: Array = ticks.call(h[b])
		for side in [-1.0, 1.0]:
			for i in ta.size() - 1:
				for j in tb.size() - 1:
					var quad := []
					for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
						var q := Vector3.ZERO
						q[axis] = side * h[axis]
						q[a] = ta[c[0]]
						q[b] = tb[c[1]]
						quad.append(q)
					if side > 0.0:
						quad.reverse()
					for k in [0, 1, 2, 0, 2, 3]:
						var q: Vector3 = quad[k]
						var inner := q.clamp(-h + Vector3.ONE * r, h - Vector3.ONE * r)
						var n := (q - inner).normalized()
						st.set_normal(n)
						st.add_vertex(inner + n * r)
	return st.commit()


## A flat slab with round corners (radius `r`) and a fine bevel, its front at +z.
static func slab(w: float, h: float, deep: float, r: float, bevel: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := func(inset: float) -> PackedVector2Array:
		var out := PackedVector2Array()
		for corner in 4:
			var c := Vector2((w / 2.0 - r) * [1, -1, -1, 1][corner], (h / 2.0 - r) * [1, 1, -1, -1][corner])
			for k in 13:
				out.append(c + Vector2.from_angle(PI / 2.0 * (corner + k / 12.0)) * (r - inset))
		return out
	var rings := []  # [outline, z, how far the normal looks forward]
	for k in 7:
		var a := PI / 2.0 * k / 6.0
		rings.append([ring.call(bevel * (1.0 - cos(a))), deep / 2.0 - bevel * (1.0 - sin(a)), a])
	rings.push_front([ring.call(0.0), -deep / 2.0, 0.0])
	var count: int = rings[0][0].size()
	for m in rings.size() - 1:
		for i in count:
			var j := (i + 1) % count
			for c in [[m, i], [m, j], [m + 1, j], [m, i], [m + 1, j], [m + 1, i]]:
				var o: PackedVector2Array = rings[c[0]][0]
				var corner: int = int(c[1]) / 13
				var out_dir := Vector2.from_angle(PI / 2.0 * (corner + (int(c[1]) % 13) / 12.0))
				var a: float = rings[c[0]][2]
				st.set_normal(Vector3(out_dir.x * cos(a), out_dir.y * cos(a), sin(a)))
				st.add_vertex(Vector3(o[c[1]].x, o[c[1]].y, rings[c[0]][1]))
	var face: PackedVector2Array = rings[-1][0]
	for i in count:
		for v in [Vector2.ZERO, face[(i + 1) % count], face[i]]:
			st.set_normal(Vector3.BACK)
			st.add_vertex(Vector3(v.x, v.y, deep / 2.0))
	st.index()
	return st.commit()


## One enamel number plate, 1 wide and 1.28 tall, standing on y = 0 and turning about its foot.
static func plate(number: String, face: Color, ink: Color, font: Font) -> Node3D:
	var hinge := Node3D.new()
	var body := Node3D.new()
	body.position.y = 0.64
	hinge.add_child(body)
	node(slab(0.94, 1.22, 0.075, 0.115, 0.022), paint(face, 0.22, 0.8), body)
	node(slab(0.84, 1.12, 0.012, 0.08, 0.004), paint(ink, 0.25, 0.6), body, Vector3(0, 0, 0.0375))
	node(slab(0.795, 1.075, 0.014, 0.062, 0.004), paint(face, 0.22, 0.8), body, Vector3(0, 0, 0.0385))
	for y in [-0.475, 0.475]:  # the screws
		var s := SphereMesh.new()
		s.radius = 0.034
		s.height = 0.030
		var screw := node(s, paint(Color("#C9A25A"), 0.3, 0.0, 0.8), body, Vector3(0, y, 0.047))
		screw.rotation_degrees.x = 90
	var l := Label3D.new()
	l.font = font
	l.text = number
	l.font_size = 320
	l.pixel_size = (0.70 if number.length() == 1 else 0.46) / 228.0
	l.modulate = ink
	l.outline_size = 0
	l.shaded = false
	l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.position = Vector3(0, 0.0, 0.0475)
	body.add_child(l)
	return hinge


## Pips of a side, in units of the half edge.
static func _pips(n: int) -> Array:
	var d := 0.50
	var all := {1: [Vector2.ZERO], 2: [Vector2(-d, -d), Vector2(d, d)], 3: [Vector2(-d, -d), Vector2.ZERO, Vector2(d, d)],
		4: [Vector2(-d, -d), Vector2(d, d), Vector2(-d, d), Vector2(d, -d)],
		5: [Vector2(-d, -d), Vector2(d, d), Vector2(-d, d), Vector2(d, -d), Vector2.ZERO],
		6: [Vector2(-d, -d), Vector2(d, d), Vector2(-d, d), Vector2(d, -d), Vector2(-d, 0), Vector2(d, 0)]}
	return all[n]


## A die with edge 1, number 1 up, its opposite sides adding up to seven.
static func die() -> Node3D:
	var root := Node3D.new()
	node(soft_box(Vector3.ONE, 0.17, 9), paint(Color("#FFFDF6"), 0.20, 0.9), root)
	var sides := [[1, Vector3.UP], [6, Vector3.DOWN], [2, Vector3.BACK], [5, Vector3.FORWARD], [3, Vector3.RIGHT], [4, Vector3.LEFT]]
	for s in sides:
		var up: Vector3 = s[1]
		var u := Vector3.RIGHT if absf(up.x) < 0.5 else Vector3.BACK
		var v := up.cross(u)
		for p in _pips(s[0]):
			var c := CylinderMesh.new()
			c.top_radius = 0.165 if s[0] == 1 else 0.108
			c.bottom_radius = c.top_radius
			c.height = 0.012
			c.radial_segments = 40
			var q: Vector2 = p * 0.5
			var n := node(c, paint(Color("#C8321F") if s[0] == 1 else NAVY, 0.6), root, up * 0.4975 + u * q.x + v * q.y)
			n.basis = Basis(u, up, u.cross(up))
	return root


## The turn that brings `value` on top.
static func show(value: int) -> Basis:
	match value:
		1:
			return Basis.IDENTITY
		6:
			return Basis(Vector3.RIGHT, PI)
		2:
			return Basis(Vector3.RIGHT, -PI / 2.0)
		5:
			return Basis(Vector3.RIGHT, PI / 2.0)
		3:
			return Basis(Vector3.BACK, PI / 2.0)
		_:
			return Basis(Vector3.BACK, -PI / 2.0)
