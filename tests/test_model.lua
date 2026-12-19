-- test_model.lua: the rules core (model/board.lua), no stub.
dofile("tests/load.lua")
local pass, fail = 0, 0
local function ok(c, what) if c then pass = pass + 1 else fail = fail + 1; print("FAIL: " .. what) end end

local function all()
	local out = {}
	for d, D in ipairs(Districts) do for i, p in ipairs(D.maps) do out[#out + 1] = { d, i, p } end end
	for i, p in ipairs(Daily) do out[#out + 1] = { "daily", i, p } end
	return out
end

-- a tiny chart: 2 - 2 across, a 1 below the left one
local tiny = { w = 3, h = 3, grade = 100, par = 30, cells = "3.2" .. "..." .. "1..", order = { { 1, 3, 2 }, { 1, 7, 1 } } }
local B = Board.new(tiny)
ok(#B.isl == 3 and #B.edges == 2, "tiny: 3 islands, 2 spans")
local across = Board.edgeBetween(B, 1, 2)
local down = Board.edgeBetween(B, 1, 3)
ok(across and down and B.edges[across].horiz and not B.edges[down].horiz, "tiny: span directions")
ok(Board.raise(B, across) and Board.raise(B, across), "two planks across")
ok(not Board.raise(B, across), "a third plank refused")
local okR, why = Board.canRaise(B, across)
ok(not okR and why == "max", "refusal says max")
ok(Board.full(B, 2), "the 2 is full")
ok(Board.raise(B, down) and Board.solved(B), "tiny solved")
ok(not Board.raise(B, down), "a full island refuses another plank")
Board.reset(B)
ok(Board.planks(B) == 0 and not Board.solved(B), "reset clears")

-- crossing: a + shape, the bridge across blocks the one down
local plus = { w = 3, h = 3, grade = 100, par = 30, cells = ".1." .. "1.1" .. ".1.", order = {} }
B = Board.new(plus)
local h = Board.edgeBetween(B, B.at[4], B.at[6])
local v = Board.edgeBetween(B, B.at[2], B.at[8])
ok(h and v and #B.cross[h] == 1, "the spans of a + cross")
Board.raise(B, h)
local o2, w2, who = Board.canRaise(B, v)
ok(not o2 and w2 == "cross" and who[1] == h, "a plank across another is refused and names it")
-- marks
ok(Board.toggleMark(B, v) == true, "mark an empty span")
ok(Board.toggleMark(B, h) == nil, "no mark on a planked span")
Board.lower(B, h)
local o3, w3 = Board.canRaise(B, v)
ok(not o3 and w3 == "mark", "a marked span refuses")

-- sealed: two 1s joined while a third island waits
local seal = { w = 5, h = 1, grade = 100, par = 30, cells = "1.2.1", order = {} }
B = Board.new(seal)
Board.raise(B, 1)
local S = Board.states(B)
ok(not next(S.sealed), "a half-full chain is not sealed")
-- three islands in a row: 1 - 2 - 1; join the left 1 to the 2 twice? refused by the 1
ok(not Board.raise(B, 1), "a 1 takes one plank")
local seal2 = { w = 5, h = 3, grade = 100, par = 30, cells = "1.1.." .. "....." .. "2...2", order = {} }
B = Board.new(seal2)
Board.raise(B, Board.edgeBetween(B, B.at[1], B.at[3]))
S = Board.states(B)
ok(S.sealed[B.at[1]] and S.sealed[B.at[3]] and next(S.badSet), "two full 1s alone are sealed off")

-- every shipped answer is valid, never crosses, never asks for 3, and building
-- it in proof order never meets a refusal or a sealed group before the end
local bad, steps, unreach, aimless = 0, 0, 0, 0
for _, m in ipairs(all()) do
	local p = m[3]
	B = Board.new(p)
	local fine = #B.order > 0
	for k, e in ipairs(B.order) do
		for _ = 1, B.sol[e] do
			if not Board.raise(B, e) then fine = false end
			steps = steps + 1
		end
		if k < #B.order and next(Board.states(B).sealed) then fine = false end
	end
	if not (fine and Board.solved(B)) then bad = bad + 1; print("bad answer", m[1], m[2]) end
	-- hints from empty solve it
	local C = Board.new(p)
	local n = 0
	while Board.hintEdge(C) and n < 200 do Board.applyHint(C, Board.hintEdge(C)); n = n + 1 end
	if not Board.solved(C) then bad = bad + 1; print("hints do not solve", m[1], m[2]) end
	-- every island reachable from island 1 over spans; every span aimable from its ends
	local seen, q = { [1] = true }, { 1 }
	while #q > 0 do
		local k = table.remove(q)
		for d = 1, 4 do
			local _, o = Board.spanFrom(C, k, d)
			if o and not seen[o] then seen[o] = true; q[#q + 1] = o end
		end
	end
	for k = 1, #C.isl do if not seen[k] then unreach = unreach + 1 end end
	for e, E in ipairs(C.edges) do
		if not Board.dirOf(C, E.a, e) or not Board.dirOf(C, E.b, e) then aimless = aimless + 1 end
	end
end
ok(bad == 0, "every shipped answer builds cleanly in proof order (" .. bad .. " bad)")
ok(unreach == 0, "every island reachable over spans (" .. unreach .. ")")
ok(aimless == 0, "every span aimable from both its islands (" .. aimless .. ")")
ok(steps > 3000, "the answers hold " .. steps .. " planks")

-- a hint takes a wrong bridge up first
B = Board.new(Districts[1].maps[1])
local wrong
for e = 1, #B.edges do if B.sol[e] == 0 and Board.canRaise(B, e) then wrong = e break end end
if wrong then
	Board.raise(B, wrong)
	ok(Board.hintEdge(B) == wrong, "the hint names the wrong bridge")
	ok(Board.applyHint(B, wrong) == "down" and B.val[wrong] == 0, "and takes it up")
end

print(pass .. " passed, " .. fail .. " failed")
os.exit(fail == 0 and 0 or 1)
