extends RefCounted
## Finished walks, kept as seed, pace, target, rule set and event log. A painting is made again by
## replaying its events, so no image is ever stored. Pure data helpers; progress.gd has the file.

const Rules = preload("res://scripts/slowstep_rules.gd")
const Painting = preload("res://scripts/painting.gd")

const LIMIT: int = 60


static func blank_record(n: int, pace: String, length: String) -> Dictionary:
    return record_of(Rules.new_walk(Rules.seed_for_walk(n), pace, Rules.target_for(length)), n)


static func record_of(state: Dictionary, n: int) -> Dictionary:
    return {
        "n": n,
        "seed": int(state["seed"]),
        "pace": str(state["pace"]),
        "target": int(state["target"]),
        "rules": int(state["born"]),
        "events": (state["events"] as Array).duplicate(true),
    }


## Rebuilds the walk from its record. Returns {} when the record is impossible.
static func replay(record: Dictionary) -> Dictionary:
    return Rules.replay(int(record["seed"]), str(record["pace"]), int(record["target"]), record["events"],
        int(record.get("rules", Rules.RULES_OLD)))


## Saves a finished walk once (by walk number), keeps the newest LIMIT and notes its picture as found.
static func finish(data: Dictionary, state: Dictionary) -> Dictionary:
    var out: Dictionary = data.duplicate(true)
    if not Rules.is_done(state):
        return out
    var n: int = int(out["walk_number"])
    if not find(out, n).is_empty():
        return out
    var walks: Array = out["walks"]
    walks.append(record_of(state, n))
    while walks.size() > LIMIT:
        walks.pop_front()
    out["found"] = with_found(out["found"], Painting.index_for(int(state["seed"])))
    return out


## Pictures found so far, in order. They stay found when a walk is deleted or drops out.
static func with_found(found: Array, picture: int) -> Array:
    var out: Array = found.duplicate()
    if not out.has(picture):
        out.append(picture)
        out.sort()
    return out


static func find(data: Dictionary, n: int) -> Dictionary:
    for record in data["walks"]:
        if int(record["n"]) == n:
            return record
    return {}


static func remove(data: Dictionary, n: int) -> Dictionary:
    var out: Dictionary = data.duplicate(true)
    out["walks"] = (out["walks"] as Array).filter(func(record: Dictionary) -> bool: return int(record["n"]) != n)
    return out
