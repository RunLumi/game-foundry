extends RefCounted
## The last four seconds of the rally, 60 pictures a second. When a goal falls they are kept: the
## puck's way is drawn on the table in chalk, and Replay shows them again slowly. What it shows is what
## the simulation did, not a second calculation.

const FRAMES := 240
const PATH := 80  # pictures in the chalk line, about a second and a third

var frames: Array = []  # [puck, near bird, far bird]
var kept: Array = []
var kept_goals := [0, 0]
var back_to := 0  # the phase a replay returns to


func clear() -> void:
	frames.clear()
	kept.clear()


func record(sim) -> void:
	frames.append([sim.puck, sim.mallet[0], sim.mallet[1]])
	if frames.size() > FRAMES:
		frames.pop_front()


## The puck's last tenth of a second, newest first.
func streak(from: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array([from])
	for k in range(1, mini(7, frames.size())):
		out.append(frames[-k - 1][0])
	return out


func keep() -> void:
	kept = frames.duplicate()
	frames.clear()


func shown_size() -> int:
	return kept.size()


func path() -> PackedVector2Array:
	var out := PackedVector2Array()
	for f in kept.slice(maxi(0, kept.size() - PATH)):
		out.append(f[0])
	return out


## Puts picture number `t` (with a fraction) on the view.
func show(view, t: float) -> void:
	var i := clampi(int(t), 0, kept.size() - 1)
	var j := mini(i + 1, kept.size() - 1)
	var part := clampf(t - i, 0.0, 1.0)
	view.puck = (kept[i][0] as Vector2).lerp(kept[j][0], part)
	view.mallets = [(kept[i][1] as Vector2).lerp(kept[j][1], part), (kept[i][2] as Vector2).lerp(kept[j][2], part)]
	view.speeds = [0.0, 0.0]
	view.queue_redraw()
