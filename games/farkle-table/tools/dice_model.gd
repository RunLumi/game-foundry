extends RefCounted
## The ivory die of Farkle Table as a 3D model: a rounded cube whose pips are drilled by the shader (dark
## lacquer in a small bowl; the one is larger and oxblood). Used by tools/render_art.gd for the dice of
## the game and for the store art. Original work, no outside assets.

const SHADER := "
shader_type spatial;
render_mode specular_schlick_ggx;
varying vec3 spot;
varying vec3 flat_n;
uniform vec3 ivory : source_color = vec3(0.96, 0.90, 0.77);
uniform vec3 lacquer : source_color = vec3(0.045, 0.075, 0.06);
uniform vec3 oxblood : source_color = vec3(0.50, 0.055, 0.035);
void vertex() { spot = VERTEX; flat_n = COLOR.rgb * 2.0 - 1.0; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec3 a = abs(spot);
	vec2 uv; int face; vec3 tx; vec3 ty;
	if (a.y >= a.x && a.y >= a.z) { uv = spot.xz; face = spot.y > 0.0 ? 1 : 6; tx = vec3(1,0,0); ty = vec3(0,0,1); }
	else if (a.x >= a.z) { uv = spot.zy; face = spot.x > 0.0 ? 3 : 4; tx = vec3(0,0,1); ty = vec3(0,1,0); }
	else { uv = spot.xy; face = spot.z > 0.0 ? 2 : 5; tx = vec3(1,0,0); ty = vec3(0,1,0); }
	vec2 pips[6]; int n = 0; float q = 0.25;
	if (face == 1 || face == 3 || face == 5) { pips[n] = vec2(0.0); n++; }
	if (face >= 2) { pips[n] = vec2(-q, -q); n++; pips[n] = vec2(q, q); n++; }
	if (face >= 4) { pips[n] = vec2(-q, q); n++; pips[n] = vec2(q, -q); n++; }
	if (face == 6) { pips[n] = vec2(-q, 0.0); n++; pips[n] = vec2(q, 0.0); n++; }
	float r = face == 1 ? 0.155 : 0.096;
	float ink = 0.0; vec2 bend = vec2(0.0); float rim = 0.0;
	for (int i = 0; i < n; i++) {
		vec2 d = uv - pips[i]; float l = length(d);
		float w = fwidth(l) * 0.9 + 0.002;
		ink = max(ink, 1.0 - smoothstep(r - w, r + w, l));
		if (l < r) { bend = d / r * 0.75; }
		rim = max(rim, 1.0 - smoothstep(0.0, 0.03, abs(l - r - 0.012)));
	}
	float grain = noise(uv * vec2(5.0, 38.0) + float(face) * 7.0) * 0.5 + noise(uv * vec2(11.0, 90.0)) * 0.5;
	vec3 body = ivory * (0.955 + 0.07 * grain);
	ALBEDO = mix(body * (1.0 - 0.10 * rim), face == 1 ? oxblood : lacquer, ink);
	ROUGHNESS = mix(0.34 + 0.08 * grain, 0.16, ink);
	SPECULAR = 0.5;
	SSS_STRENGTH = 0.0;
	vec3 up = normalize(NORMAL);
	vec3 t = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(tx, 0.0)).xyz);
	vec3 b = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(ty, 0.0)).xyz);
	NORMAL = normalize(up - (t * bend.x + b * bend.y) * ink * 0.9 * -1.0);
}"
## How to turn the cube so that a number lies on top (+Y).
const TOP := {1: Vector3(0, 0, 0), 6: Vector3(PI, 0, 0), 2: Vector3(-PI / 2, 0, 0), 5: Vector3(PI / 2, 0, 0), 3: Vector3(0, 0, PI / 2), 4: Vector3(0, 0, -PI / 2)}

static var _mesh: ArrayMesh
static var _stuff: ShaderMaterial


static func die(number: int, turn: float = 0.0) -> MeshInstance3D:
	if _mesh == null:
		_mesh = _rounded(0.5, 0.115, 40)
		var shader := Shader.new()
		shader.code = SHADER
		_stuff = ShaderMaterial.new()
		_stuff.shader = shader
	var node := MeshInstance3D.new()
	node.mesh = _mesh
	node.material_override = _stuff
	node.basis = Basis(Vector3.UP, turn) * Basis.from_euler(TOP[number])
	return node


## A cube of half size h with round edges, as a subdivided box pushed onto a rounded box.
static func _rounded(h: float, r: float, n: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis in 3:
		for side in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = side
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := normal.cross(u)
			for i in n:
				for j in n:
					var quad: Array = []
					for c in [[0, 0], [1, 0], [1, 1], [0, 1]]:
						var p := normal * h + u * (_ease((i + c[0]) / float(n)) * h) + v * (_ease((j + c[1]) / float(n)) * h)
						var core := p.clamp(Vector3.ONE * (r - h), Vector3.ONE * (h - r))
						var out := (p - core).normalized()
						quad.append([core + out * r, out])
					for k in [0, 2, 1, 0, 3, 2]:
						st.set_normal(quad[k][1])
						st.add_vertex(quad[k][0])
	return st.commit()


## More points near the edges, where the surface bends.
static func _ease(t: float) -> float:
	var x := t * 2.0 - 1.0
	return signf(x) * (1.0 - pow(1.0 - absf(x), 1.7))
