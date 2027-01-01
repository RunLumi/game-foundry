extends RefCounted
## Where the striker would go: to the first piece it meets, over one rail at most. The same sizes as sim.gd, so the
## line never promises something else than the stroke does (tests/test_aim.gd).

const Sim = preload("res://scripts/sim.gd")


## {"line": the striker's way, "hit": the piece or -1, "ghost": where the striker is then, "out": which way the piece
## goes, "on": which way the striker goes on, "falls": the striker itself would go down}
static func path(sim, from: Vector2, dir: Vector2, rails: int = 1) -> Dictionary:
	var line := PackedVector2Array([from])
	var at := from
	var way := dir.normalized()
	for leg in rails + 1:
		var wall := _wall(at, way)
		var hit := -1
		var near: float = wall[0]
		for i in range(1, Sim.COUNT):
			if sim.on[i] == 1:
				var t := _meets(at, way, sim.pos[i], Sim.STRIKER + Sim.COIN)
				if t >= 0.0 and t < near:
					near = t
					hit = i
		var hole := _hole(at, way)
		if hole >= 0.0 and hole < near:
			line.append(at + way * hole)
			return {"line": line, "hit": -1, "ghost": line[-1], "out": Vector2.ZERO, "on": Vector2.ZERO, "falls": true}
		at += way * near
		line.append(at)
		if hit >= 0:
			var out: Vector2 = (sim.pos[hit] - at).normalized()
			var push := (1.0 + Sim.COIN_KEEP) * way.dot(out) / (1.0 / Sim.MASS + 1.0)
			return {"line": line, "hit": hit, "ghost": at, "out": out, "on": way - out * (push / Sim.MASS), "falls": false}
		way = (Vector2(-way.x * Sim.RAIL_KEEP, way.y) if wall[1] else Vector2(way.x, -way.y * Sim.RAIL_KEEP)).normalized()
	return {"line": line, "hit": -1, "ghost": at, "out": Vector2.ZERO, "on": Vector2.ZERO, "falls": false}


## Distance to the rail ahead, and whether it is one of the two at the sides.
static func _wall(at: Vector2, way: Vector2) -> Array:
	var tx := INF
	var ty := INF
	if absf(way.x) > 0.00001:
		tx = ((Sim.SIZE - Sim.STRIKER if way.x > 0.0 else Sim.STRIKER) - at.x) / way.x
	if absf(way.y) > 0.00001:
		ty = ((Sim.SIZE - Sim.STRIKER if way.y > 0.0 else Sim.STRIKER) - at.y) / way.y
	return [maxf(0.0, minf(tx, ty)), tx < ty]


static func _meets(at: Vector2, way: Vector2, middle: Vector2, least: float) -> float:
	var d := middle - at
	var along := d.dot(way)
	if along <= 0.0:
		return -1.0
	var off := d.length_squared() - along * along
	if off >= least * least:
		return -1.0
	return maxf(0.0, along - sqrt(least * least - off))


static func _hole(at: Vector2, way: Vector2) -> float:
	var first := -1.0
	for hole in Sim.pockets():
		var t := _meets(at, way, hole, Sim.POCKET)
		if t >= 0.0 and (first < 0.0 or t < first):
			first = t
	return first
