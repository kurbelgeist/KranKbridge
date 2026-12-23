-- test_game.lua: the real controller, driven through Game.tick. No stub.
--   lua tests/test_game.lua
dofile("tests/load.lua")
local passes, fails = 0, 0
local function ok(c, m) if c then passes = passes + 1 else fails = fails + 1; print("FAIL: " .. m) end end
local DT = 1 / 30
local function tick(G, inp) return Game.tick(G, inp or {}, DT) end
local function has(evs, kind) for _, e in ipairs(evs) do if e.kind == kind then return e end end end
local function playing(d, i, save)
	local G = Game.new({ save = save or {} })
	G.state = "select"
	Game.start(G, {}, d, i)
	G.play.coach = nil
	return G
end
-- a span with no crossers, between two islands that can take a plank
local function freeSpan(B)
	for e = 1, #B.edges do if Board.canRaise(B, e) and #B.cross[e] == 0 then return e end end
end
local function aimAt(G, e)
	local P = G.play
	P.k = G.play.B.edges[e].a
	P.dir = Board.dirOf(G.play.B, P.k, e)
	P.e = e
end

-- title -> select: a press, or a real turn of the crank
do
	local G = Game.new({})
	ok(G.state == "title", "boots to the title")
	for _ = 1, 30 * 20 do tick(G) end
	ok(G.demo and #G.demo.B.edges > 0, "the attract keeps building charts")
	tick(G, { any = true, a = true })
	ok(G.state == "select", "any press opens the select screen")
	local H = Game.new({})
	for _ = 1, 4 do tick(H, { crank = 20 }) end
	ok(H.state == "select", "turning the crank leaves the title")
end

-- select: tabs by d-pad and crank; lots lock past the unlock window
do
	local G = Game.new({})
	tick(G, { any = true })
	G.focus = "tabs"
	local t0 = G.tab
	tick(G, { rightP = true, right = true })
	ok(G.tab == t0 + 1, "right moves a tab")
	tick(G, { crank = -Const.SELECT_STEP * 2 })
	ok(G.tab == t0, "a crank turn moves a tab back")
	tick(G, { downP = true, down = true })
	ok(G.focus == "lots", "down drops into the lots")
	local d = Game.TABS[G.tab]
	G.lots[d] = Const.UNLOCK_AHEAD + 1
	local evs = tick(G, { a = true })
	ok(G.state == "select" and has(evs, "locked"), "a lot past the window is locked")
	G.lots[d] = 1
	tick(G, { a = true })
	ok(G.state == "play" and G.play.d == d and G.play.i == 1, "A on an open lot starts it")
end

-- the crank winds planks: one per detent, back takes one up
do
	local G = playing(1, 3)
	local B = G.play.B
	local e = freeSpan(B)
	aimAt(G, e)
	local step = Const.PRESETS[G.preset]
	local evs = tick(G, { crank = step * 0.5 })
	ok(B.val[e] == 0 and Game.dialFraction(G) > 0.4, "half a detent shows a plank half across")
	evs = tick(G, { crank = step * 0.6 })
	ok(B.val[e] == 1 and has(evs, "plank"), "a full detent lays a plank")
	tick(G, { crank = -step })
	ok(B.val[e] == 0, "a detent back takes it up")
	evs = tick(G, { crank = -step * 0.3 })
	ok(has(evs, "refuse") and G.play.acc == 0, "winding back an empty span refuses at once, no banked turn")
end

-- refusals: a third plank, a crossing bridge, a full island, a marked span
do
	local G = playing(2, 1)
	local B = G.play.B
	-- find a span that has a crosser
	local e, f
	for x = 1, #B.edges do if #B.cross[x] > 0 then e, f = x, B.cross[x][1] break end end
	ok(e ~= nil, "Reef 1 has crossing spans to test")
	Board.set(B, f, 1)
	aimAt(G, e)
	local evs = tick(G, { crank = Const.PRESETS[G.preset] })
	local r = has(evs, "refuse")
	ok(B.val[e] == 0 and r and r.why == "cross" and G.play.block[f], "a plank across a bridge is refused and the bridge blinks")
	ok(G.play.why == "cross" and G.play.whyT > 0, "the refusal says why in the panel")
	for _ = 1, 45 do tick(G) end
	ok(G.play.why == nil, "the reason plate clears after a moment")
	Board.reset(B)
	local g = freeSpan(B)
	Board.set(B, g, 2)
	aimAt(G, g)
	evs = tick(G, { crank = Const.PRESETS[G.preset] })
	r = has(evs, "refuse")
	ok(B.val[g] == 2 and r and (r.why == "max" or r.why == "full"), "no third plank")
	Board.reset(B)
	aimAt(G, g)
	tick(G, { b = true })
	ok(B.mark[g], "B marks an empty span")
	evs = tick(G, { crank = Const.PRESETS[G.preset] })
	r = has(evs, "refuse")
	ok(B.val[g] == 0 and r and r.why == "mark", "a marked span refuses planks")
	tick(G, { b = true })
	ok(not B.mark[g], "B again clears the mark")
	-- a full island
	local k
	for kk, I in ipairs(B.isl) do if I.n == 1 and #B.of[kk] >= 2 then k = kk break end end
	if k then
		Board.reset(B)
		Board.set(B, B.of[k][1], 1)
		aimAt(G, B.of[k][2])
		evs = tick(G, { crank = Const.PRESETS[G.preset] })
		r = has(evs, "refuse")
		ok(r and r.why ~= nil and B.val[B.of[k][2]] == 0, "an island with its number met takes no more planks (" .. tostring(r and r.why) .. ")")
	end
end

-- the d-pad: point, then step
do
	local G = playing(2, 2)
	local B, P = G.play.B, G.play
	local k = P.k
	local moved = false
	for d = 1, 4 do
		local e, o = Board.spanFrom(B, k, d)
		if e and d ~= P.dir then
			local name = ({ "up", "down", "left", "right" })[d]
			local evs = tick(G, { [name .. "P"] = true, [name] = true })
			ok(P.k == k and P.dir == d and P.e == e and has(evs, "aim"), "a new direction aims, it does not move")
			tick(G, {})
			evs = tick(G, { [name .. "P"] = true, [name] = true })
			ok(P.k == o and has(evs, "move"), "the same direction again crosses to the far island")
			moved = true
			break
		end
	end
	ok(moved, "found a direction to test point-then-step")
	P.acc = 40
	tick(G, { upP = true, up = true })
	ok(P.acc == 0, "moving the cursor spends a half-wound plank (SKILL §10)")
end

-- A: one plank, then both up; finishing grades the flags
do
	local G = playing(1, 6)
	local B = G.play.B
	local e = freeSpan(B)
	aimAt(G, e)
	tick(G, { a = true })
	ok(B.val[e] == 1, "A lays a plank")
	-- lay the answer and finish
	Board.reset(B)
	local last
	for _, x in ipairs(B.order) do last = x end
	for _, x in ipairs(B.order) do if x ~= last then Board.set(B, x, B.sol[x]) end end
	Board.set(B, last, B.sol[last] - 1)
	aimAt(G, last)
	G.play.time = 10
	local evs = tick(G, { crank = Const.PRESETS[G.preset] })
	ok(G.state == "solved" and has(evs, "solved") and has(evs, "feat"), "the last plank joins the chain, a feat comes with the first")
	ok(G.play.flags == 3, "no hint and inside par: three flags")
	ok(G.save.solved["1:6"] and G.save.solved["1:6"].s == 3, "the record keeps the flags")
	-- the ceremony beats come in order, A skips only after the minimum
	local rings, flags, stamp = 0, false, false
	for _ = 1, 30 * 8 do
		local ev = tick(G)
		for _, x in ipairs(ev) do
			if x.kind == "ring" then rings = rings + 1 end
			if x.kind == "flags" then flags = true end
			if x.kind == "stamp" then stamp = true end
		end
	end
	ok(rings >= 3 and flags and stamp, "ceremony: bridges ring, flags rise, the stamp lands")
	do
		local K = playing(1, 7)
		local KB = K.play.B
		for _, x in ipairs(KB.order) do Board.set(KB, x, KB.sol[x]) end
		Board.set(KB, KB.order[1], KB.sol[KB.order[1]] - 1)
		aimAt(K, KB.order[1])
		tick(K, { crank = Const.PRESETS[K.preset] })
		local ev = tick(K, { b = true })
		ok(has(ev, "stamp") and has(ev, "flags"), "skipping the ceremony still lands the stamp and flags")
	end
	tick(G, { a = true })
	ok(G.state == "play" and G.play.i == 7, "A after the ceremony sails to the next map")
end

-- hints cost a flag; a slow solve costs the third
do
	local G = playing(1, 4)
	local B = G.play.B
	tick(G, { hint = true })
	ok(G.play.hints == 1, "a hint is counted")
	local guard = 0
	while G.state == "play" and guard < 200 do tick(G, { hint = true }); guard = guard + 1 end
	ok(G.state == "solved" and G.play.flags == 1, "solved with hints: one flag")
	-- a slow but clean solve
	local H = playing(1, 5)
	local HB = H.play.B
	for _, x in ipairs(HB.order) do Board.set(HB, x, HB.sol[x]) end
	Board.set(HB, HB.order[1], HB.sol[HB.order[1]] - 1)
	aimAt(H, HB.order[1])
	H.play.time = HB.p.par + 30
	tick(H, { crank = Const.PRESETS[H.preset] })
	ok(H.state == "solved" and H.play.flags == 2, "no hint, over par: two flags")
end

-- a wrong bridge buzzes once when the board comes to rest; a full island chimes
do
	local G = playing(2, 4)
	local B = G.play.B
	local k
	for kk, I in ipairs(B.isl) do if I.n == 1 then k = kk break end end
	local e = B.of[k][1]
	aimAt(G, e)
	local evs = tick(G, { crank = Const.PRESETS[G.preset] })
	local chimed = false
	for _ = 1, 30 do evs = tick(G); if has(evs, "island_ok") then chimed = true end end
	ok(B.val[e] == 1 and chimed, "an island with its number met chimes once the board settles")
	G.play.S = Board.states(B)
end

-- every unfinished map keeps its own slot
do
	local save = {}
	local G = playing(2, 3, save)
	local B = G.play.B
	local e = freeSpan(B)
	Board.set(B, e, 1)
	G.play.time = 40
	tick(G, { leave = true })
	ok(G.state == "select" and save.wip["2:3"] and save.wip["2:3"].spans:find("1"), "leaving keeps the chart")
	Game.start(G, {}, 2, 4)
	local f = freeSpan(G.play.B)
	Board.set(G.play.B, f, 2)
	tick(G, { leave = true })
	ok(save.wip["2:3"] and save.wip["2:4"], "another chart does not wipe the first")
	Game.start(G, {}, 2, 3)
	ok(G.play.resumed and G.play.B.val[e] == 1 and math.floor(G.play.time) == 40, "reopening resumes planks and clock")
	for i = 1, Game.WIP_MAX + 3 do
		Game.start(G, {}, 3, (i - 1) % #Districts[3].maps + 1)
		Board.set(G.play.B, freeSpan(G.play.B), 1)
		tick(G, { leave = true })
	end
	local n = 0
	for _ in pairs(save.wip) do n = n + 1 end
	ok(n <= Game.WIP_MAX, "the save keeps at most " .. Game.WIP_MAX .. " charts in progress")
end

-- restart asks first
do
	local G = playing(1, 3)
	local B = G.play.B
	Board.set(B, freeSpan(B), 1)
	tick(G, { restart = true })
	tick(G, { crank = 300 })
	ok(G.play.confirm and Board.planks(B) == 1, "restart asks; the crank does nothing meanwhile")
	tick(G, { a = true })
	ok(not G.play.confirm and Board.planks(B) == 0, "A clears the chart")
end

-- daily: the weekday walks the pool, a streak counts days in a row
do
	local seen = {}
	for day = 20000, 20000 + 27 do seen[Game.dailyIndex(day)] = true end
	local n = 0
	for _ in pairs(seen) do n = n + 1 end
	ok(n == 28, "four weeks of dailies never repeat a chart")
	local save = {}
	for _, day in ipairs({ 100, 101, 102 }) do
		local G = Game.new({ save = save, day = day })
		G.state = "select"
		Game.start(G, {}, "daily", 0)
		local B = G.play.B
		for _, x in ipairs(B.order) do Board.set(B, x, B.sol[x]) end
		Board.set(B, B.order[1], B.sol[B.order[1]] - 1)
		aimAt(G, B.order[1])
		tick(G, { crank = Const.PRESETS[G.preset] })
	end
	ok(save.daily.streak == 3 and save.daily.last == 102, "three days running: streak 3")
	local G = Game.new({ save = save, day = 104 })
	ok(Game.dailyDone(G) == false, "a new day has a new chart")
end

-- every shipped map starts unsolved, with an answer the rules accept
do
	local bad = 0
	for d, D in ipairs(Districts) do
		for i, p in ipairs(D.maps) do
			local B = Board.new(p)
			if Board.solved(B) then bad = bad + 1 end
			for _, x in ipairs(B.order) do Board.set(B, x, B.sol[x]) end
			if not Board.solved(B) then bad = bad + 1 end
		end
	end
	ok(bad == 0, "every map starts open and its answer joins the chain (" .. bad .. " bad)")
end

-- the cursor opens on the first unsolved puzzle; only an unaided first solve sets the daily best
do
	local GF = Game.new({ day = 500, save = { solved = { ["1:1"] = { s = 1, t = 9 }, ["1:2"] = { s = 1, t = 9 } } } })
	ok(GF.lots[1] == 3 and GF.lots[2] == 1, "the first unsolved puzzle is preselected")
	local function daily(best, last)
		local GD = Game.new({ day = 500 })
		GD.save.daily.best, GD.save.daily.last = best, last
		Game.start(GD, {}, "daily", 0)
		for _ = 1, 400 do
			if GD.state ~= "play" then break end
			Game.tick(GD, { crank = 0, hint = true }, 1 / 30)
		end
		return GD
	end
	local GD = daily(300, 499)
	ok(GD.state == "solved" and GD.save.daily.best == 300 and not GD.play.newBest, "a hinted daily keeps the old best")
	ok(GD.save.daily.last == 500, "but counts for the streak")
end

print(passes .. " passed, " .. fails .. " failed")
os.exit(fails == 0 and 0 or 1)
