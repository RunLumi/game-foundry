extends RefCounted
## Pure hint logic for Good Eye (contract in hint_log.gd).
## Good Eye keeps no wrong marks: the only thing a player sets is the line, so a hint never
## reports a "mistake". A step is one press of a control: Turn (10 degrees) or Move (0.03),
## the same amounts main.gd passes to its handlers. The target is the lowest-error cut the
## presses can reach from the current line, found by a breadth-first search that uses the
## same arithmetic as ShapeBoard. The nudge names the control group for the next press;
## the reveal is that press.

const TURN := 10.0
const MOVE := 0.03
const LIMIT := 0.26
const EVEN_TEXT := "The keys cannot get closer. Cut when you are ready."
const NOT_CROSSING_TEXT := "Move the line across the paper first."
const TURN_TEXT := "Turn the line. Press Hint again for one step."
const MOVE_TEXT := "Move the line. Press Hint again for one step."
const WHY_TURN := "The closest cut that the keys can reach has another angle."
const WHY_MOVE := "The closest cut that the keys can reach has this angle, so only its place has to change."

const Geometry = preload("res://scripts/split_geometry.gd")


## The next hint for a line at `angle` (degrees) and `offset` (shape units) on `shape`.
static func next_hint(shape: PackedVector2Array, angle: float, offset: float) -> Dictionary:
    var nodes: Array = _explore(angle, offset)
    var best: Dictionary = _best(shape, nodes)
    if best.is_empty():
        return _none(_t(NOT_CROSSING_TEXT))
    if best["key"] == nodes[0]["key"]:
        return _none(_t(EVEN_TEXT))
    var step: Dictionary = best["first"]
    var group := str(step["kind"])
    return {"kind": "reveal", "cells": [], "area": [], "group": group, "step": step,
        "text": _t(TURN_TEXT if group == "turn" else MOVE_TEXT),
        "reveal_text": _t("Turned one step.") if group == "turn" else _t("Moved one step."),
        "why": _t(WHY_TURN if best["turns"] else WHY_MOVE)}


## The line after one press of `step` ({"kind": "turn"|"move", "amount": float}).
## Mirrors ShapeBoard.rotate_line and ShapeBoard.move_line exactly.
static func apply_step(angle: float, offset: float, step: Dictionary) -> Dictionary:
    var amount := float(step["amount"])
    if step["kind"] == "turn":
        var flipped := posmod(int(floorf((angle + amount + 90.0) / 180.0)), 2) == 1
        return {"angle": wrapf(angle + amount + 90.0, 0.0, 180.0) - 90.0, "offset": -offset if flipped else offset}
    return {"angle": angle, "offset": clampf(offset + amount, -LIMIT, LIMIT)}


static func _none(text_value: String) -> Dictionary:
    return {"kind": "none", "cells": [], "area": [], "text": text_value, "why": text_value}


static func _steps() -> Array:
    return [
        {"kind": "turn", "amount": TURN},
        {"kind": "turn", "amount": -TURN},
        {"kind": "move", "amount": MOVE},
        {"kind": "move", "amount": -MOVE},
    ]


static func _state_key(angle: float, offset: float) -> String:
    return "%d|%d" % [roundi(angle * 10.0), roundi(offset * 1000000.0)]


## Breadth-first walk over every line the presses can reach. Index 0 is the start.
## Each node records the first press taken from the start on its shortest path.
static func _explore(angle: float, offset: float) -> Array:
    var start := {"key": _state_key(angle, offset), "angle": angle, "offset": offset, "first": {}, "turns": false}
    var nodes: Array = [start]
    var known := {start["key"]: true}
    var cursor := 0
    while cursor < nodes.size():
        var current: Dictionary = nodes[cursor]
        cursor += 1
        for step in _steps():
            var moved := apply_step(current["angle"], current["offset"], step)
            var key := _state_key(moved["angle"], moved["offset"])
            if known.has(key):
                continue
            known[key] = true
            var first: Dictionary = current["first"] if not current["first"].is_empty() else step
            nodes.append({"key": key, "angle": moved["angle"], "offset": moved["offset"], "first": first,
                "turns": current["turns"] or step["kind"] == "turn"})
    return nodes


## Lowest-error valid node. Ties keep the earlier node, which has fewer presses (and the
## start wins a tie, so an already-best line reports "none").
static func _best(shape: PackedVector2Array, nodes: Array) -> Dictionary:
    var best := {}
    var best_error := INF
    for node in nodes:
        var result: Dictionary = Geometry.evaluate(shape, node["angle"], node["offset"])
        if result.get("valid", false) and float(result["error"]) < best_error:
            best_error = float(result["error"])
            best = node
    return best


static func _t(text: String) -> String:
    return str(TranslationServer.translate(text))
