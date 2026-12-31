"""Named deductions for Akari boards, without guessing. Mirrors games/akari-evening/scripts/logic.gd.

A board is (n, walls) with walls {cell: count}; count -1 is a house without a number.
trace() solves a board from empty with these rules, the easiest first:
  full   a house has all its lamps: its other sides stay dark
  sides  a house needs every side that is left
  only   a dark square can be lit from one square only
  short  a lamp here would leave a house short of its number
  cut    a lamp here would leave a square dark for good
  follow a lamp here forces steps that end in a contradiction
"""
LAMP, DARK = 1, 2
RULES = ("full", "sides", "only", "short", "cut", "follow")


class Logic:
    def __init__(self, n, walls, base):
        self.n, self.walls = n, walls
        self.open = [p for p in range(n * n) if p not in walls]
        self.sees = {p: base.rays(p, n, walls) for p in self.open}
        self.sides = {w: [q for q in base.neighbors(w, n) if q not in walls]
                      for w in sorted(walls) if walls[w] >= 0}

    def place(self, state, p, value):
        """A new state with p decided; a lamp also darkens every square it sees."""
        out = dict(state)
        out[p] = value
        if value == LAMP:
            for q in self.sees[p]:
                out[q] = DARK
        return out

    def broken(self, state):
        for w, sides in self.sides.items():
            lamps = sum(state.get(q) == LAMP for q in sides)
            free = sum(q not in state for q in sides)
            if lamps > self.walls[w] or lamps + free < self.walls[w]:
                return True
        return any(self.dead(state, p) for p in self.open)

    def dead(self, state, p):
        return all(state.get(q) == DARK for q in [p] + self.sees[p])

    def easy(self, state):
        """(rule, cell, value) by the first three rules, or None."""
        for w, sides in self.sides.items():
            lamps = sum(state.get(q) == LAMP for q in sides)
            free = [q for q in sides if q not in state]
            if free and lamps == self.walls[w]:
                return "full", free[0], DARK
        for w, sides in self.sides.items():
            lamps = sum(state.get(q) == LAMP for q in sides)
            free = [q for q in sides if q not in state]
            if free and lamps + len(free) == self.walls[w]:
                return "sides", free[0], LAMP
        for p in self.open:
            around = [p] + self.sees[p]
            if any(state.get(q) == LAMP for q in around):
                continue
            free = [q for q in around if q not in state]
            if len(free) == 1:
                return "only", free[0], LAMP
        return None

    def step(self, state):
        found = self.easy(state)
        if found:
            return found
        free = [p for p in self.open if p not in state]
        for rule in ("short", "cut"):
            for p in free:
                after = self.place(state, p, LAMP)
                if rule == "short":
                    bad = any(sum(after.get(q) == LAMP for q in s) + sum(q not in after for q in s) < self.walls[w]
                              or sum(after.get(q) == LAMP for q in s) > self.walls[w] for w, s in self.sides.items())
                else:
                    bad = any(self.dead(after, q) for q in self.open)
                if bad:
                    return rule, p, DARK
        for p in free:
            for value, other in ((LAMP, DARK), (DARK, LAMP)):
                after = self.place(state, p, value)
                while not self.broken(after):
                    more = self.easy(after)
                    if not more:
                        break
                    after = self.place(after, more[1], more[2])
                if self.broken(after):
                    return "follow", p, other
        return None

    def trace(self):
        """(solved, list of rules used)."""
        state, used = {}, []
        while len(state) < len(self.open):
            found = self.step(state)
            if not found:
                return False, used
            used.append(found[0])
            state = self.place(state, found[1], found[2])
        return not self.broken(state), used
