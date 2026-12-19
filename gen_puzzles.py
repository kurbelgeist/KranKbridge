"""gen_puzzles.py: seeded generator for KranKbridge maps -> puzzles/*.txt.

Grows a random bridge network (straight spans between islands, no crossings,
no touching islands), writes the numbers, and keeps only maps the prover in
hashisolve.py finishes. Re-running replaces the content; the text files ship.
    python3 gen_puzzles.py [district ...]
"""
import random, sys, os
from multiprocessing import Pool
from hashisolve import Map, Solver, grade, render, blank

HERE = os.path.dirname(os.path.abspath(__file__))

# name: (w, h, count, islands lo..hi, seed, max tier)
DISTRICTS = {
    "shallows": (7, 7, 24, (9, 12), 101, 2),
    "reef": (9, 8, 30, (13, 17), 202, 3),
    "lagoon": (11, 8, 30, (17, 22), 303, 3),
    "straits": (12, 9, 30, (22, 27), 404, 3),
    "storm": (14, 10, 30, (28, 34), 505, 3),
    "daily": (9, 8, 119, (13, 19), 606, 3),
}


def grow(w, h, target, rng):
    grid = [["." for _ in range(w)] for _ in range(h)]
    isl = {}
    br = {}   # cell -> (horiz, n) for bridge cells
    spans = []

    def free(r, c):
        return 0 <= r < h and 0 <= c < w and grid[r][c] == "." and (r, c) not in br

    def lonely(r, c, src):
        # an island may not touch another orthogonally (except we check src too)
        for dr, dc in ((0, 1), (1, 0), (0, -1), (-1, 0)):
            if (r + dr, c + dc) in isl:
                return False
        return True
    r0, c0 = rng.randrange(h), rng.randrange(w)
    isl[(r0, c0)] = 0
    grid[r0][c0] = "I"
    tries = 0
    while len(isl) < target and tries < 4000:
        tries += 1
        (r, c) = rng.choice(list(isl))
        dr, dc = rng.choice(((0, 1), (1, 0), (0, -1), (-1, 0)))
        L = rng.randint(2, max(2, (w if dc else h) // 2))
        cells = []
        ok = True
        rr, cc = r + dr, c + dc
        for k in range(L):
            if not free(rr, cc):
                ok = False
                break
            cells.append((rr, cc))
            rr, cc = rr + dr, cc + dc
        if not ok or not cells:
            continue
        end = cells.pop()
        if not cells or not lonely(end[0], end[1], (r, c)):
            continue
        n = 1 if rng.random() < 0.55 else 2
        isl[end] = 0
        grid[end[0]][end[1]] = "I"
        for cell in cells:
            br[cell] = (dc != 0, n)
        isl[(r, c)] += n
        isl[end] += n
        spans.append(((r, c), end, n))
    if len(isl) < target:
        return None
    # loops: join visible pairs not yet joined, sometimes
    rows = []
    for r in range(h):
        row = ""
        for c in range(w):
            if (r, c) in isl:
                row += "0"
            elif (r, c) in br:
                hz, n = br[(r, c)]
                row += ("-=" if hz else '|"')[n - 1]
            else:
                row += "."
        rows.append(row)
    M = Map([row.replace("0", "1") for row in rows])
    val = M.answer()
    for e, (i, j, horiz, cells) in enumerate(M.edges):
        if val[e] == 0 and rng.random() < 0.25:
            if all(rows[r][c] == "." for (r, c) in cells):
                crosses = any(val[f] > 0 for f in M.cross[e])
                if not crosses:
                    val[e] = 1 if rng.random() < 0.6 else 2
    # numbers
    nums = [0] * len(M.isl)
    for e, (i, j, _, _) in enumerate(M.edges):
        nums[i] += max(0, val[e])
        nums[j] += max(0, val[e])
    if any(n == 0 or n > 8 for n in nums):
        return None
    out = [list("." * w) for _ in range(h)]
    for k, (r, c, _) in enumerate(M.isl):
        out[r][c] = str(nums[k])
    M2 = Map(["".join(r) for r in out])
    return render(M2, val), M2


def attempt(args):
    w, h, lo, hi, seed, maxtier = args
    rng = random.Random(seed)
    for _ in range(400):
        g = grow(w, h, rng.randint(lo, hi), rng)
        if not g:
            continue
        rows, M = g
        S = Solver(Map(blank(rows)))
        ans = S.solve(maxtier)
        if ans is None:
            continue
        Mb = Map(rows)
        if ans != Mb.answer():
            continue
        return rows, grade(S)
    return None


def canon(rows):
    b = blank(rows)
    vs = [b, b[::-1], [r[::-1] for r in b], [r[::-1] for r in b[::-1]]]
    return min("/".join(v) for v in vs)


def district(name):
    w, h, count, (lo, hi), seed, maxtier = DISTRICTS[name]
    jobs = [(w, h, lo, hi, seed * 100000 + k, maxtier) for k in range(count * 4)]
    with Pool() as pool:
        res = [r for r in pool.map(attempt, jobs) if r]
    seen, out = set(), []
    for rows, g in res:
        k = canon(rows)
        if k not in seen:
            seen.add(k)
            out.append((g, rows))
    if len(out) < count:
        raise SystemExit("%s: only %d maps" % (name, len(out)))
    # an even spread of grades, sorted
    # an even spread over the grades found, the top third drawn from tiers 2-3
    out.sort(key=lambda t: t[0])
    pick = [out[round(i * (len(out) - 1) / (count - 1))] for i in range(count)]
    hard = [t for t in out if t[0] >= 200 and t not in pick]
    i = len(pick) - 1
    while hard and sum(1 for t in pick if t[0] >= 200) < count // 3 and i > count // 2:
        if pick[i][0] < 200:
            pick[i] = hard.pop()
        i -= 1
    pick.sort(key=lambda t: t[0])
    path = os.path.join(HERE, "puzzles", name + ".txt")
    with open(path, "w") as f:
        f.write("# KranKbridge '%s'. Generated by gen_puzzles.py; compiled and\n" % name)
        f.write("# re-proved by build_puzzles.py. '.' water, '1'-'8' an island,\n")
        f.write("# '-' '=' a single/double bridge across, '|' '\"' a single/double down.\n\n")
        for k, (g, rows) in enumerate(pick, 1):
            f.write("# %d w %d h %d grade %d\n" % (k, w, h, g))
            f.write("\n".join(rows) + "\n\n")
    print(name, len(pick), "maps, grades", pick[0][0], "..", pick[-1][0])


if __name__ == "__main__":
    for name in (sys.argv[1:] or list(DISTRICTS)):
        district(name)
