extends RefCounted
## The board's own constellation: the order in which a gold line joins its stars once the board is
## solved (drawn by plate.gd). Visual only; never part of the rules.


## Orders star cell indices (board size n, row-major) into one path that starts at the smallest
## index: nearest neighbour first, then stretches are turned round while that makes the path
## shorter, so the line does not cross itself. Every star appears exactly once.
static func chain(stars: Array, n: int) -> Array:
    var pool: Array = stars.map(func(v: Variant) -> int: return int(v))
    pool.sort()
    var out: Array = []
    if pool.is_empty():
        return out
    out.append(pool.pop_front())
    while not pool.is_empty():
        var best: int = 0
        for j in range(1, pool.size()):  # sorted: on ties the smaller index stays
            if _apart(out[-1], pool[j], n) < _apart(out[-1], pool[best], n) - 0.0001:
                best = j
        out.append(pool.pop_at(best))
    var better := true
    while better:
        better = false
        for a in range(1, out.size() - 1):
            for b in range(a + 1, out.size()):
                var before := _apart(out[a - 1], out[a], n)
                var after := _apart(out[a - 1], out[b], n)
                if b + 1 < out.size():
                    before += _apart(out[b], out[b + 1], n)
                    after += _apart(out[a], out[b + 1], n)
                if after < before - 0.0001:
                    var turned: Array = out.slice(a, b + 1)
                    turned.reverse()
                    out = out.slice(0, a) + turned + out.slice(b + 1)
                    better = true
    return out


static func _apart(a: int, b: int, n: int) -> float:
    return _cell_position(a, n).distance_to(_cell_position(b, n))


static func _cell_position(index: int, n: int) -> Vector2:
    var row: int = floori(float(index) / float(n))
    return Vector2(row, index - row * n)
