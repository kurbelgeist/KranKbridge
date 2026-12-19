"""Tests for build_puzzles.py and hashisolve.py: the rejections, and a brute
force that every Shallows and Reef map has exactly one answer."""
import os, sys
import build_puzzles as BP
from hashisolve import Map, Solver, connected, blank

passes = fails = 0


def ok(cond, what):
    global passes, fails
    if cond:
        passes += 1
    else:
        fails += 1
        print("FAIL:", what)


def rejects(rows, grade, needle, what):
    p = {"k": 1, "w": len(rows[0]), "h": len(rows), "grade": grade, "rows": rows}
    try:
        BP.prove(p, "t")
        ok(False, what + " (accepted)")
    except BP.BuildError as e:
        ok(needle in str(e), what + " (said: %s)" % e)


def count(M, limit=2):
    """Every answer by backtracking (sums, crossings, then connectivity)."""
    E = len(M.edges)
    val = [0] * E
    need = [n for (_, _, n) in M.isl]
    left = [len(M.of[k]) for k in range(len(M.isl))]
    found = [0]

    def go(e):
        if found[0] >= limit:
            return
        if e == E:
            if all(x == 0 for x in need) and connected(M, val):
                found[0] += 1
            return
        i, j = M.edges[e][0], M.edges[e][1]
        left[i] -= 1
        left[j] -= 1
        for v in (0, 1, 2):
            if v > need[i] or v > need[j]:
                break
            if v and any(val[f] for f in M.cross[e] if f < e):
                break
            need[i] -= v
            need[j] -= v
            val[e] = v
            if (left[i] > 0 or need[i] == 0) and (left[j] > 0 or need[j] == 0) \
                    and need[i] <= 2 * left[i] and need[j] <= 2 * left[j]:
                go(e + 1)
            need[i] += v
            need[j] += v
            val[e] = 0
        left[i] += 1
        left[j] += 1
    go(0)
    return found[0]


# a good tiny map
good = ["2-2..", ".....", "1...."]
# the prover finishes a plain map
M = Map(["2=2"])
ok(Solver(Map(blank(["2=2"]))).solve() == [2], "two 2s take a double")
rejects(["2-2", "..."], 100, "wrong", "a sum that is not met")
rejects(["1-1.", "....", "1-1."], 100, "wrong", "two networks")
rejects(["1x1"], 100, "unknown", "a stray mark")
rejects(["12.", "..."], 100, "touch", "touching islands")
rejects(["1.1", "-..", "..."], 100, "broken", "no answer drawn")
# ambiguous: a ring of 3s has two answers (doubles on the sides or on top
# and bottom) -> the prover must stall
ring = ["3-3", '"."', "3-3"]
ok(count(Map(blank(ring))) == 2, "the ring of 3s has two answers (brute force)")
ok(count(Map(blank(["2-2", "|.|", "2-2"]))) == 1, "a ring of 2s has one (two doubles would split it)")
rejects(ring, 100, "guess", "an ambiguous map is rejected")
# a grade that lies
rejects(["2=2"], 999, "grade", "a grade that does not match")
# crossing: a bridge across closes the one down through it
cr = [".1.", "1-1", ".1."]
ok(count(Map(blank([".1.", "1.1", ".1."]))) == 0, "crossing 1s have no answer")

# every Shallows and Reef map: exactly one answer
here = os.path.dirname(os.path.abspath(__file__))
for name in ("shallows", "reef"):
    maps = BP.parse(open(os.path.join(here, "puzzles", name + ".txt")).read(), name)
    bad = [p["k"] for p in maps if count(Map(blank(p["rows"]))) != 1]
    ok(not bad, "%s: every map has exactly one answer (bad: %s)" % (name, bad))

# the whole build passes
ok(BP.build(write=False) == 263, "the shipped build re-proves 263 maps")
print("%d passed, %d failed" % (passes, fails))
sys.exit(1 if fails else 0)
