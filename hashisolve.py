"""hashisolve.py: the rules of a bridges (Hashi) map and a deduction-only prover.

A map is a W x H grid of water and islands; an island carries 1..8, the number
of bridges that end on it. Bridges run straight (row or column) between two
islands with only water between them, at most two on one pair, never crossing.
Every island's number is met and all islands are one network.

Text form, one row per line: '.' water, '1'-'8' an island, '-' '=' a single /
double bridge across, '|' '"' a single / double bridge down. The same text is
both the map (islands) and its answer (bridges).

The prover only uses steps a person can take, cheapest first, to a fixpoint:
  tier 1 COUNT   an island's number against what its edges can still carry;
         CROSS   a bridge that is down closes every edge that crosses it.
  tier 2 CLOSE   a span that would seal a group of full islands off from the
                 rest is out; LAST a group with one way out must take it.
  tier 3 TRY     assume a span, run tiers 1-2; a contradiction proves otherwise.
Every step is sound, so finishing proves the answer unique and guess-free.
"""

HB = {"-": 1, "=": 2}
VB = {"|": 1, '"': 2}


class Map:
    def __init__(self, rows):
        self.rows = [r for r in rows]
        self.h = len(rows)
        self.w = len(rows[0])
        assert all(len(r) == self.w for r in rows), "ragged map"
        self.isl = []           # (r, c, n)
        self.at = {}
        for r, row in enumerate(rows):
            for c, ch in enumerate(row):
                if ch.isdigit():
                    self.at[(r, c)] = len(self.isl)
                    self.isl.append((r, c, int(ch)))
        # edges: nearest island to the right and below
        self.edges = []         # (a, b, horiz, cells)
        self.of = [[] for _ in self.isl]
        for i, (r, c, _) in enumerate(self.isl):
            for dr, dc, horiz in ((0, 1, True), (1, 0, False)):
                rr, cc, cells = r + dr, c + dc, []
                while 0 <= rr < self.h and 0 <= cc < self.w and (rr, cc) not in self.at:
                    cells.append((rr, cc))
                    rr, cc = rr + dr, cc + dc
                if (rr, cc) in self.at and cells:
                    j = self.at[(rr, cc)]
                    e = len(self.edges)
                    self.edges.append((i, j, horiz, cells))
                    self.of[i].append(e)
                    self.of[j].append(e)
        self.cross = [[] for _ in self.edges]
        cellsets = [set(e[3]) for e in self.edges]
        for e, (_, _, he, _) in enumerate(self.edges):
            for f, (_, _, hf, _) in enumerate(self.edges):
                if f > e and he != hf and cellsets[e] & cellsets[f]:
                    self.cross[e].append(f)
                    self.cross[f].append(e)

    def answer(self):
        """The bridges written into the text, per edge (None if the text has no bridges)."""
        val = []
        anyb = False
        for (i, j, horiz, cells) in self.edges:
            ch = self.rows[cells[0][0]][cells[0][1]]
            v = (HB if horiz else VB).get(ch, 0)
            for (r, c) in cells:
                if (HB if horiz else VB).get(self.rows[r][c], 0) != v:
                    v = -1
            val.append(v)
            anyb = anyb or v > 0
        return val if anyb else None

    def check(self, val):
        """Is `val` (per edge) a valid answer? Returns (ok, why)."""
        for k, (r, c, n) in enumerate(self.isl):
            s = sum(val[e] for e in self.of[k])
            if s != n:
                return False, "island %d,%d has %d of %d" % (r, c, s, n)
        for e in range(len(self.edges)):
            if val[e] > 0:
                for f in self.cross[e]:
                    if val[f] > 0:
                        return False, "bridges cross"
        if not connected(self, val):
            return False, "not one network"
        return True, ""


def connected(M, val, only=None):
    n = len(M.isl)
    parent = list(range(n))

    def find(x):
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x
    for e, (i, j, _, _) in enumerate(M.edges):
        if val[e] > 0:
            parent[find(i)] = find(j)
    return len({find(i) for i in range(n)}) == 1


class Contradiction(Exception):
    pass


class Solver:
    def __init__(self, M):
        self.M = M
        self.lo = [0] * len(M.edges)
        self.hi = []
        for (i, j, _, _) in M.edges:
            self.hi.append(min(2, M.isl[i][2], M.isl[j][2]))
        self.order = []         # edges in the order they were settled, with their value
        self.settled = [False] * len(M.edges)
        self.tier = 0
        self.uses = {1: 0, 2: 0, 3: 0}

    def copy(self):
        S = Solver.__new__(Solver)
        S.M, S.lo, S.hi = self.M, self.lo[:], self.hi[:]
        S.order, S.settled = [], self.settled[:]
        S.tier, S.uses = 0, {1: 0, 2: 0, 3: 0}
        return S

    def note(self):
        for e in range(len(self.lo)):
            if not self.settled[e] and self.lo[e] == self.hi[e]:
                self.settled[e] = True
                self.order.append((e, self.lo[e]))

    # ---------------------------------------------------------------- tier 1
    def tier1(self):
        M, lo, hi = self.M, self.lo, self.hi
        changed = True
        any_ = False
        while changed:
            changed = False
            self.passes = getattr(self, "passes", 0) + 1
            for k, (_, _, n) in enumerate(M.isl):
                es = M.of[k]
                slo = sum(lo[e] for e in es)
                shi = sum(hi[e] for e in es)
                if slo > n or shi < n:
                    raise Contradiction()
                for e in es:
                    a = max(lo[e], n - (shi - hi[e]))
                    b = min(hi[e], n - (slo - lo[e]))
                    if a > b:
                        raise Contradiction()
                    if a != lo[e] or b != hi[e]:
                        lo[e], hi[e] = a, b
                        changed = True
                        slo = sum(lo[x] for x in es)
                        shi = sum(hi[x] for x in es)
            for e in range(len(lo)):
                if lo[e] > 0:
                    for f in M.cross[e]:
                        if lo[f] > 0:
                            raise Contradiction()
                        if hi[f] > 0:
                            hi[f] = 0
                            changed = True
            any_ = any_ or changed
        return any_

    # ---------------------------------------------------------------- tier 2
    def groups(self, extra=None):
        M = self.M
        n = len(M.isl)
        parent = list(range(n))

        def find(x):
            while parent[x] != x:
                parent[x] = parent[parent[x]]
                x = parent[x]
            return x
        for e, (i, j, _, _) in enumerate(M.edges):
            if self.lo[e] > 0 or e == extra:
                parent[find(i)] = find(j)
        g = {}
        for i in range(n):
            g.setdefault(find(i), []).append(i)
        return list(g.values()), find

    def closed(self, group, lo):
        M = self.M
        for k in group:
            if sum(lo[e] for e in M.of[k]) != M.isl[k][2]:
                return False
        return True

    def tier2(self):
        M, lo, hi = self.M, self.lo, self.hi
        n = len(M.isl)
        # LAST: a group (not everything) with one way out must take it; none is a contradiction
        groups, find = self.groups()
        if len(groups) > 1:
            for g in groups:
                gs = set(g)
                outs = [e for k in g for e in M.of[k]
                        if hi[e] > 0 and ((M.edges[e][0] in gs) != (M.edges[e][1] in gs))]
                outs = list(set(outs))
                if not outs:
                    raise Contradiction()
                if len(outs) == 1 and lo[outs[0]] == 0:
                    lo[outs[0]] = 1
                    return True
        # CLOSE: raising a span to v must not seal a full group off from the rest
        for e in range(len(lo)):
            if lo[e] == hi[e]:
                continue
            for v in (hi[e], lo[e] + 1) if hi[e] > lo[e] + 1 else (hi[e],):
                if v <= 0:
                    continue
                trial = lo[:]
                trial[e] = v
                groups2, find2 = self.groups(extra=e)
                g = [k for k in range(n) if find2(k) == find2(M.edges[e][0])]
                if len(g) < n and self.closed(g, trial):
                    # v is impossible; and since lo..v-1 remain, cap below v
                    if v == hi[e]:
                        hi[e] = v - 1
                    else:
                        continue
                    if lo[e] > hi[e]:
                        raise Contradiction()
                    return True
        return False

    def fix(self, upto):
        """Run tiers up to `upto` to a fixpoint."""
        while True:
            if self.tier1():
                self.uses[1] += 1
                self.note()
                continue
            if upto >= 2 and self.tier2():
                self.uses[2] += 1
                self.tier = max(self.tier, 2)
                self.note()
                continue
            break
        self.note()

    def done(self):
        return all(self.lo[e] == self.hi[e] for e in range(len(self.lo)))

    def tier3(self):
        for e in range(len(self.lo)):
            if self.lo[e] == self.hi[e]:
                continue
            for v in range(self.lo[e], self.hi[e] + 1):
                T = self.copy()
                T.lo[e] = T.hi[e] = v
                try:
                    T.fix(2)
                    if T.done() and not connected(self.M, T.lo):
                        raise Contradiction()
                except Contradiction:
                    if v == self.lo[e]:
                        self.lo[e] = v + 1
                    else:
                        self.hi[e] = v - 1
                    if self.lo[e] > self.hi[e]:
                        raise Contradiction()
                    return True
        return False

    def solve(self, maxtier=3):
        """Returns the answer per edge if the prover finishes, else None."""
        try:
            self.fix(2 if maxtier >= 2 else 1)
            self.tier = max(self.tier, 1)
            while not self.done():
                if maxtier >= 3 and self.tier3():
                    self.uses[3] += 1
                    self.tier = 3
                    self.fix(2)
                    continue
                return None
        except Contradiction:
            return None
        if not connected(self.M, self.lo):
            return None
        return self.lo[:]


def grade(S):
    # the tier needed, then how long the chain of steps ran
    return 100 * max(1, S.tier) + min(99, getattr(S, "passes", 0) + 3 * S.uses[2] + 8 * S.uses[3])


def render(M, val):
    g = [list(r) for r in M.rows]
    for r in range(M.h):
        for c in range(M.w):
            if not g[r][c].isdigit():
                g[r][c] = "."
    for e, (i, j, horiz, cells) in enumerate(M.edges):
        if val[e] > 0:
            ch = ("-=" if horiz else '|"')[val[e] - 1]
            for (r, c) in cells:
                g[r][c] = ch
    return ["".join(r) for r in g]


def blank(rows):
    return ["".join(ch if ch.isdigit() else "." for ch in r) for r in rows]
