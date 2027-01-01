extends RefCounted
## 1 to n once in each row and column of an n x n board (n is 4 to 7), plus arithmetic cages.
## Cage operators: + addition, × multiplication, − absolute difference,
## ÷ exact quotient, = one-cell value. No copying third-party level packs.

const SMALLEST: int = 4
const LARGEST: int = 7
const MOST_CELLS: int = 4

static func size_of(level: Dictionary) -> int:
    return int(level.get("size", SMALLEST))

## The rows from top to bottom, then the columns from left to right, as lists of squares.
static func lines(n: int) -> Array:
    var out: Array = []
    for row in range(n):
        out.append(range(row * n, row * n + n))
    for col in range(n):
        out.append(range(col, n * n, n))
    return out

static func same_line(a: int, b: int, n: int) -> bool:
    return a != b and (int(a / n) == int(b / n) or a % n == b % n)

static func label(cage: Dictionary) -> String:
    if str(cage["op"]) == "=":
        return str(int(cage["target"]))
    return "%d%s" % [int(cage["target"]), str(cage["op"])]

static func blank(level: Dictionary) -> Array:
    var a: Array = []
    a.resize(size_of(level) * size_of(level))
    a.fill(0)
    return a

static func valid_entries(level: Dictionary, raw: Variant) -> bool:
    var n: int = size_of(level)
    if typeof(raw) != TYPE_ARRAY or raw.size() != n * n:
        return false
    for v in raw:
        if typeof(v) not in [TYPE_INT, TYPE_FLOAT]:
            return false
        var num: float = float(v)
        if not is_finite(num) or floorf(num) != num or num < 0.0 or num > float(n):
            return false
    return true

static func _adjacent(a: int, b: int, n: int) -> bool:
    return absi(int(a / n) - int(b / n)) + absi(a % n - b % n) == 1

static func valid_level(level: Dictionary) -> bool:
    var n: int = int(level.get("size", 0))
    if n < SMALLEST or n > LARGEST or typeof(level.get("cages")) != TYPE_ARRAY:
        return false
    var unique: Dictionary = {}
    for cage in level["cages"]:
        var cells: Array = cage["cells"]
        var op: String = str(cage["op"])
        var target: int = int(cage["target"])
        if cells.size() < 1 or cells.size() > MOST_CELLS or target < 1:
            return false
        if op not in ["+", "×", "−", "÷", "="]:
            return false
        if (cells.size() == 1) != (op == "="):
            return false
        if cells.size() > 2 and op not in ["+", "×"]:
            return false
        var discovered: Dictionary = {}
        var pending: Array = [int(cells[0])]
        while not pending.is_empty():
            var here: int = pending.pop_back()
            if discovered.has(here):
                continue
            discovered[here] = true
            for p in cells:
                if _adjacent(here, int(p), n) and not discovered.has(int(p)):
                    pending.append(int(p))
        if discovered.size() != cells.size():
            return false
        for id in cells:
            var cell: int = int(id)
            if cell < 0 or cell >= n * n or unique.has(cell):
                return false
            unique[cell] = true
    return unique.size() == n * n

static func _no_conflict(entries: Array, n: int) -> bool:
    for line in lines(n):
        var seen: int = 0
        for cell in line:
            var bit: int = 1 << int(entries[cell])
            if bit > 1 and seen & bit:
                return false
            seen |= bit
    return true

static func _cage_satisfied(cage: Dictionary, entries: Array) -> bool:
    var nums: Array = []
    for id in cage["cells"]:
        var v: int = int(entries[int(id)])
        if v == 0:
            return false
        nums.append(v)
    return meets(cage, nums)

## Whether these numbers, one for each square of the cage, meet its clue.
static func meets(cage: Dictionary, nums: Array) -> bool:
    var target: int = int(cage["target"])
    match str(cage["op"]):
        "=":
            return nums[0] == target
        "+":
            var total: int = 0
            for v in nums:
                total += int(v)
            return total == target
        "×":
            var product: int = 1
            for v in nums:
                product *= int(v)
            return product == target
        "−":
            return absi(int(nums[0]) - int(nums[1])) == target
        "÷":
            var big: int = maxi(int(nums[0]), int(nums[1]))
            var small: int = mini(int(nums[0]), int(nums[1]))
            return big % small == 0 and int(big / small) == target
    return false

static func _partial_ok(level: Dictionary, entries: Array) -> bool:
    if not _no_conflict(entries, size_of(level)):
        return false
    for cage in level["cages"]:
        if not _cage_ok(cage, entries, size_of(level)):
            return false
    return true

## One cage's share of _partial_ok: complete and wrong, or a partial bound already broken.
static func _cage_ok(cage: Dictionary, entries: Array, n: int) -> bool:
    var complete_cage: bool = true
    var sum_known: int = 0
    var product_known: int = 1
    var remaining: int = 0
    for id in cage["cells"]:
        var value: int = int(entries[int(id)])
        if value == 0:
            complete_cage = false
            remaining += 1
        else:
            sum_known += value
            product_known *= value
    var target: int = int(cage["target"])
    if complete_cage:
        return _cage_satisfied(cage, entries)
    if cage["op"] == "+":
        return not (sum_known + remaining > target or sum_known + remaining * n < target)
    if cage["op"] == "×":
        return not (target % product_known != 0 or product_known > target or product_known * int(pow(n, remaining)) < target)
    return true

## Every conflict on the board, in a fixed order: rows, then columns, then cages.
## Empty exactly when has_conflict() is false.
static func problems(level: Dictionary, entries: Array) -> Array:
    var found: Array = []
    var n: int = size_of(level)
    var all: Array = lines(n)
    for i in range(all.size()):
        found.append_array(_duplicate_problems("row" if i < n else "column", i % n, all[i], entries))
    for i in range(level["cages"].size()):
        var cage: Dictionary = level["cages"][i]
        if not _cage_ok(cage, entries, size_of(level)):
            found.append({
                "kind": "cage",
                "index": i,
                "cells": cage["cells"].duplicate(),
                "label": label(cage),
            })
    return found

static func _duplicate_problems(kind: String, index: int, line: Array, entries: Array) -> Array:
    var values: Array = []
    for id in line:
        var v: int = int(entries[int(id)])
        if v != 0 and not values.has(v):
            values.append(v)
    values.sort()
    var found: Array = []
    for digit in values:
        var holding: Array = []
        for id in line:
            if int(entries[int(id)]) == digit:
                holding.append(int(id))
        if holding.size() >= 2:
            found.append({"kind": kind, "index": index, "digit": digit, "cells": holding})
    return found

static func complete(level: Dictionary, entries: Array) -> bool:
    if not valid_entries(level, entries):
        return false
    for entry in entries:
        if int(entry) == 0:
            return false
    return _partial_ok(level, entries)

## Read-only views for feedback (motion and status); no rule changes.
static func has_conflict(level: Dictionary, entries: Array) -> bool:
    return not _partial_ok(level, entries)

static func cage_done(cage: Dictionary, entries: Array) -> bool:
    return _cage_satisfied(cage, entries)

## Counts answers by plain search, without the reasons of logic.gd: a second opinion on every board.
static func count_solutions(level: Dictionary, limit: int = 2) -> int:
    if not valid_level(level):
        return 0
    var n: int = size_of(level)
    var cage_of: Array = blank(level)
    for i in range(level["cages"].size()):
        for id in level["cages"][i]["cells"]:
            cage_of[int(id)] = i
    var rows: Array = []
    rows.resize(n)
    rows.fill(0)
    return _search(level, blank(level), cage_of, rows, rows.duplicate(), limit)

## Always goes on with the square that has the fewest numbers left.
static func _search(level: Dictionary, entries: Array, cage_of: Array, rows: Array, cols: Array, limit: int) -> int:
    var n: int = size_of(level)
    var best: int = -1
    var options: Array = []
    for cell in range(n * n):
        if int(entries[cell]) != 0:
            continue
        var cage: Dictionary = level["cages"][cage_of[cell]]
        var here: Array = []
        for digit in range(1, n + 1):
            if (int(rows[cell / n]) | int(cols[cell % n])) & (1 << digit):
                continue
            entries[cell] = digit
            if _cage_ok(cage, entries, n):
                here.append(digit)
        entries[cell] = 0
        if best < 0 or here.size() < options.size():
            best = cell
            options = here
            if here.size() < 2:
                break
    if best < 0:
        return 1
    var found: int = 0
    for digit in options:
        entries[best] = digit
        rows[best / n] |= 1 << int(digit)
        cols[best % n] |= 1 << int(digit)
        found += _search(level, entries, cage_of, rows, cols, limit - found)
        rows[best / n] &= ~(1 << int(digit))
        cols[best % n] &= ~(1 << int(digit))
        entries[best] = 0
        if found >= limit:
            break
    return found
