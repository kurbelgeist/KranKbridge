-- game.lua: the controller. Plain Lua: Game.tick(G, input, dt) -> events.
--
-- States: title (attract: a real chart joined bridge by bridge), select
-- (tabs: Daily, five seas, Feats), play, solved (the flags ceremony).
-- input = { crank = degrees this frame, up/down/left/right = held,
--           upP/downP/leftP/rightP/a/b/any = pressed this frame,
--           hint/restart/leave = system-menu requests }
-- main.lua owns sound and motion: every event here has exactly one owner there.

Game = {}

local TABS <const> = { "daily", 1, 2, 3, 4, 5, "feats" }
Game.TABS = TABS
local SEA_IDS <const> = { "shallows", "reef", "lagoon", "straits", "storm" }

local function ev(evs, kind, t)
	t = t or {}
	t.kind = kind
	-- a refusal in play says why for a moment, in the panel
	if kind == "refuse" and Game.current and Game.current.play and Game.current.state == "play" then
		Game.current.play.why, Game.current.play.whyT = t.why, 1.2
	end
	evs[#evs + 1] = t
	return t
end

local function key(d, i) return d .. ":" .. i end

function Game.new(opts)
	opts = opts or {}
	local save = opts.save or {}
	save.solved = save.solved or {}
	save.daily = save.daily or { last = -1, streak = 0, best = 0 }
	save.feats = save.feats or {}
	save.planks = save.planks or 0
	save.wip = save.wip or {}
	local G = {
		state = "title", t = 0, save = save, day = opts.day or 0,
		preset = Const.PRESETS[opts.preset] and opts.preset or Const.PRESET_DEFAULT,
		tab = 2, focus = "lots", lots = { 1, 1, 1, 1, 1 }, featCursor = 1, selAcc = 0,
		demoIdx = 0, rep = {},
	}
	for d, D in ipairs(Districts) do
		for i = 1, #D.maps do if not save.solved[key(d, i)] then G.lots[d] = i break end end
	end
	Game.newDemo(G)
	return G
end

function Game.setPreset(G, name) if Const.PRESETS[name] then G.preset = name end end
function Game.setDay(G, day) G.day = day end

-- ---------------------------------------------------------------- progress

function Game.record(G, d, i) return G.save.solved[key(d, i)] end

function Game.solvedIn(G, d)
	local k = 0
	for i = 1, #Districts[d].maps do if G.save.solved[key(d, i)] then k = k + 1 end end
	return k
end

function Game.isOpen(G, d, i) return i <= Game.solvedIn(G, d) + Const.UNLOCK_AHEAD end

function Game.totalSolved(G)
	local k = 0
	for _ in pairs(G.save.solved) do k = k + 1 end
	return k
end

-- the daily pool is sorted by grade; the weekday picks a band (Monday easiest,
-- Sunday hardest) and the week number walks through it. 1970-01-01 was a Thursday.
function Game.weekday(day) return (day + 3) % 7 end -- 0 = Monday
function Game.dailyIndex(day)
	local per = #Daily // 7
	return Game.weekday(day) * per + (day // 7) % per + 1
end
function Game.dailyMap(G) return Daily[Game.dailyIndex(G.day)] end

-- progress toward a feat, for the Feats tab: current, goal (nil if all-or-nothing)
function Game.featProgress(G, id)
	local s = G.save
	for d, name in ipairs(SEA_IDS) do
		if id == name then return Game.solvedIn(G, d), #Districts[d].maps end
	end
	if id == "planks" then return math.min(1000, s.planks), 1000 end
	if id == "maps_100" then return math.min(100, Game.totalSolved(G)), 100 end
	if id == "streak_7" then
		local live = (s.daily.last == G.day or s.daily.last == G.day - 1) and (s.daily.streak or 0) or 0
		return math.min(7, live), 7
	end
	if id == "flags_10" then
		local k = 0
		for _, r in pairs(s.solved) do if r.s >= 3 then k = k + 1 end end
		return math.min(10, k), 10
	end
	return nil
end

-- every unfinished map keeps its own slot in the save (save.wip), so a quit,
-- a sleep or a peek at another lot never costs a long Storm Isles map. At
-- most Game.WIP_MAX slots; the oldest goes first.
Game.WIP_MAX = 24

local function wipKey(d, i, day)
	if d == "daily" then return "daily:" .. tostring(day) end
	return tostring(d) .. ":" .. tostring(i)
end
Game.wipKey = wipKey

function Game.snapshot(G)
	local P = G.play
	if G.state ~= "play" or not P then return end
	local B = P.B
	local vals, any = {}, false
	for e = 1, #B.edges do
		local v = B.mark[e] and 3 or B.val[e]
		vals[e] = tostring(v)
		if v > 0 then any = true end
	end
	local wip = G.save.wip
	local k = wipKey(P.d, P.i, P.day or G.day)
	if not any then wip[k] = nil return end
	G.save.wipSeq = (G.save.wipSeq or 0) + 1
	wip[k] = { spans = table.concat(vals), time = P.time, hints = P.hints, seq = G.save.wipSeq }
	local keys = {}
	for kk in pairs(wip) do keys[#keys + 1] = kk end
	if #keys > Game.WIP_MAX then
		table.sort(keys, function(a, b) return (wip[a].seq or 0) < (wip[b].seq or 0) end)
		for j = 1, #keys - Game.WIP_MAX do wip[keys[j]] = nil end
	end
end

local function restore(G, P)
	local c = G.save.wip[wipKey(P.d, P.i, P.day or G.day)]
	if not c or type(c.spans) ~= "string" then return false end
	local B = P.B
	-- planks go down one by one; any the rules would refuse are not ours: dropped
	for e = 1, math.min(#B.edges, #c.spans) do
		local v = tonumber(c.spans:sub(e, e)) or 0
		if v == 3 then B.mark[e] = true
		else for _ = 1, math.min(2, v) do Board.raise(B, e) end end
	end
	P.time = tonumber(c.time) or 0
	P.hints = tonumber(c.hints) or 0
	return true
end

function Game.inProgress(G, d, i)
	return G.save.wip[wipKey(d, i, G.day)] ~= nil
end
function Game.dailyDone(G) return G.save.daily.last == G.day end

-- ---------------------------------------------------------------- demo

-- the attract title joins real charts, plank by plank, in proof order
function Game.newDemo(G)
	G.demoIdx = G.demoIdx % 12 + 1
	local d = 1 + (G.demoIdx % 2)                 -- Shallows and Reef
	local maps = Districts[d].maps
	local p = maps[(G.demoIdx * 7) % #maps + 1]
	G.demo = { B = Board.new(p), k = 0, sub = 0, t = -0.8, hold = 0, last = nil, lastT = 9 }
end

local function tickDemo(G, dt)
	local D = G.demo
	D.t = D.t + dt
	D.lastT = D.lastT + dt
	local B = D.B
	if D.k < #B.order then
		if D.t > 0.45 then
			D.t = 0
			local e = B.order[D.k + 1]
			Board.set(B, e, B.val[e] + 1)
			D.last, D.lastT = e, 0
			if B.val[e] >= B.sol[e] then D.k = D.k + 1 end
		end
	else
		D.hold = D.hold + dt
		if D.hold > 4.5 then Game.newDemo(G) end
	end
end

-- ---------------------------------------------------------------- play

function Game.start(G, evs, d, i)
	local p
	if d == "daily" then p = Game.dailyMap(G) else p = Districts[d].maps[i] end
	local B = Board.new(p)
	G.play = {
		B = B, d = d, i = i, acc = 0, day = (d == "daily") and G.day or nil,
		time = 0, hints = 0, flash = {}, block = {}, blockIsl = {}, planks = 0, grow = nil,
	}
	local P = G.play
	P.resumed = restore(G, P)
	-- the cursor stands on an island facing one of its spans: near the middle,
	-- or on the first Shallows map at the proof's first span (the easiest plank)
	local e0 = Board.centreEdge(B)
	if d == 1 and i == 1 and not P.resumed then e0 = B.order[1] or e0 end
	P.k = B.edges[e0].a
	P.dir = Board.dirOf(B, P.k, e0)
	P.e = e0
	-- the first Shallows maps teach: three short coach plates
	if d == 1 and i <= 2 and not P.resumed then
		P.coach, P.coachT = (i == 1) and 1 or 3, 0
	end
	P.S = Board.states(B)
	G.state, G.t = "play", 0
	ev(evs, "state", { state = "play" })
	ev(evs, "start", { w = B.w })
end

local function dirs(G, inp, dt)
	-- pressed edges plus held auto-repeat, one move per frame at most
	local out = {}
	for _, d in ipairs({ "up", "down", "left", "right" }) do
		if inp[d .. "P"] then
			out[d] = true
			G.rep[d] = -Const.REPEAT_DELAY
		elseif inp[d] then
			G.rep[d] = (G.rep[d] or 0) + dt
			if G.rep[d] >= Const.REPEAT_EVERY then
				G.rep[d] = 0
				out[d] = true
			end
		else
			G.rep[d] = nil
		end
	end
	return out
end

Game.SETTLE = 0.6

function Game.settled(P) return (P.settle or 9) >= Game.SETTLE end

local function checkUnits(G)
	local P = G.play
	P.S = Board.states(P.B)
	P.settle = 0
	P.changes = (P.changes or 0) + 1
end

-- the board came to rest: chime for islands newly full, buzz once if it
-- holds a mistake it did not hold at the last rest
local function settleNow(G, evs)
	local P = G.play
	local B = P.B
	P.okAck = P.okAck or {}
	local met = 0
	for k = 1, #B.isl do
		if P.S.isl[k] == "ok" and not P.S.sealed[k] then
			if not P.okAck[k] then P.okAck[k] = true; met = met + 1 end
		else
			P.okAck[k] = nil
		end
	end
	if met > 0 then ev(evs, "island_ok", { n = met, tier = 2 }) end
	local ack = P.badAck or {}
	for k in pairs(P.S.badSet) do
		if not ack[k] then ev(evs, "unit_bad") break end
	end
	P.badAck = P.S.badSet
end

function Game.recheck(G) checkUnits(G) end

local function award(G, evs, id)
	if G.save.feats[id] then return end
	G.save.feats[id] = true
	for _, f in ipairs(Const.FEATS) do
		if f.id == id then ev(evs, "feat", { id = id, name = f.name }) end
	end
end

local function finish(G, evs)
	local P = G.play
	local flags = 1
	if P.hints == 0 then
		flags = 2
		if P.time <= P.B.p.par then flags = 3 end
	end
	P.flags = flags
	P.coach = nil
	local s = G.save
	s.wip[wipKey(P.d, P.i, P.day or G.day)] = nil
	local secs = math.floor(P.time + 0.5)
	P.secs = secs
	if P.d == "daily" then
		local D, day = s.daily, P.day or G.day
		-- only the first, unaided solve of a day can set the best
		local first = D.last ~= day
		if D.last < day or D.last > day + 1 then
			D.streak = (D.last == day - 1) and D.streak + 1 or 1
			D.last = day
		end
		P.newBest = first and P.hints == 0 and (D.best == 0 or secs < D.best)
		if P.newBest then D.best = secs end
		award(G, evs, "daily")
		if D.streak >= 7 then award(G, evs, "streak_7") end
	else
		local k = key(P.d, P.i)
		local old = s.solved[k]
		P.newBest = not old or secs < old.t
		s.solved[k] = { t = old and math.min(old.t, secs) or secs, s = math.max(old and old.s or 0, flags) }
		if Game.solvedIn(G, P.d) == #Districts[P.d].maps then award(G, evs, SEA_IDS[P.d]) end
		if P.d == 5 then
			award(G, evs, "first_storm")
			if P.hints == 0 then award(G, evs, "no_hint_storm") end
		end
		if P.d == 3 and secs <= 120 and P.hints == 0 then award(G, evs, "fast_lagoon") end
		local three = 0
		for _, r in pairs(s.solved) do if r.s >= 3 then three = three + 1 end end
		if three >= 10 then award(G, evs, "flags_10") end
		if Game.totalSolved(G) >= 100 then award(G, evs, "maps_100") end
	end
	award(G, evs, "first_span")
	G.state, G.t = "solved", 0
	P.grow = nil
	ev(evs, "solved", { tier = 3, flags = flags })
	ev(evs, "state", { state = "solved" })
	ev(evs, "save")
end

local function afterChange(G, evs)
	checkUnits(G)
	if Board.solved(G.play.B) then finish(G, evs) end
end

local function blinkSpans(P, list) for _, f in ipairs(list) do P.block[f] = 0.8 end end
local function blinkIsl(P, list) for _, k in ipairs(list) do P.blockIsl[k] = 0.8 end end

-- one plank more (dir 1) or less (dir -1) on span e; refusals explain themselves
local function wind(G, evs, e, dir)
	local P = G.play
	local B = P.B
	if dir > 0 then
		local ok, why, who = Board.canRaise(B, e)
		if not ok then
			if why == "cross" then blinkSpans(P, who)
			elseif why == "full" then blinkIsl(P, who)
			elseif why == "mark" or why == "max" then P.block[e] = 0.8 end
			ev(evs, "refuse", { why = why })
			return false
		end
		Board.raise(B, e)
	else
		if not Board.lower(B, e) then
			ev(evs, "refuse", { why = "empty" })
			return false
		end
	end
	P.flash[e] = 0.35
	P.planks = P.planks + (dir > 0 and 1 or 0)
	if dir > 0 then
		G.save.planks = G.save.planks + 1
		if G.save.planks >= 1000 then award(G, evs, "planks") end
	end
	ev(evs, "plank", { v = B.val[e], dir = dir, tier = 1, len = #B.edges[e].cells })
	afterChange(G, evs)
	return true
end

local function tickPlay(G, inp, dt, evs)
	local P = G.play
	local B = P.B
	if P.whyT then P.whyT = P.whyT - dt; if P.whyT <= 0 then P.whyT, P.why = nil, nil end end
	for _, t in ipairs({ P.flash, P.block, P.blockIsl }) do
		for k, v in pairs(t) do
			t[k] = v - dt
			if t[k] <= 0 then t[k] = nil end
		end
	end
	local was = P.settle or 9
	if math.abs(inp.crank or 0) < 1 then P.settle = was + dt end   -- (a hand rarely stops on a detent)
	if was < Game.SETTLE and (P.settle or 9) >= Game.SETTLE then settleNow(G, evs) end

	if inp.leave then
		Game.snapshot(G)
		G.state, G.focus, G.t = "select", "lots", 0
		ev(evs, "state", { state = "select" })
		ev(evs, "save")
		return
	end
	if inp.restart then
		P.confirm = true
		ev(evs, "ask")
		return
	end
	if P.confirm then
		if inp.a then
			Board.reset(B)
			P.S = Board.states(B)
			P.time, P.acc, P.confirm = 0, 0, nil
			P.badAck, P.settle, P.okAck = {}, nil, {}
			P.flash, P.block, P.blockIsl = {}, {}, {}
			ev(evs, "restart")
		elseif inp.b then
			P.confirm = nil
			ev(evs, "keep")
		end
		return
	end
	if not P.coach or (P.changes or 0) > 0 then P.time = P.time + dt end
	if P.coach then
		P.coachT = P.coachT + dt
		P.coachChanges0 = P.coachChanges0 or (P.changes or 0)
		local did = (P.changes or 0) - P.coachChanges0
		if P.coach == 1 and P.coachT > 2 and (did >= 1 or P.coachT > 20) then P.coach, P.coachT = 2, 0; P.coachChanges0 = P.changes or 0
		elseif P.coach == 2 and P.coachT > 3 and (did >= 3 or P.coachT > 16) then P.coach, P.coachT = 3, 0; P.coachChanges0 = P.changes or 0
		elseif P.coach == 3 and P.coachT > 10 then P.coach = nil end
	end
	if inp.hint then
		local e = Board.hintEdge(B)
		if e then
			local how = Board.applyHint(B, e)
			P.hints = P.hints + 1
			P.flash[e] = 1.2
			P.e = e
			P.k = B.edges[e].a
			P.dir = Board.dirOf(B, P.k, e)
			P.acc = 0
			ev(evs, "hint", { e = e, how = how })
			afterChange(G, evs)
			if G.state ~= "play" then return end
		end
	end

	-- the d-pad: point, then step. A direction the cursor's island has a span
	-- in aims the crank at that span; the same direction again crosses it to
	-- the island on the far side. With no span that way it jumps to the nearest
	-- island that way. Any change spends a half-wound plank (SKILL §10).
	local mv = dirs(G, inp, dt)
	for d, name in ipairs({ "up", "down", "left", "right" }) do
		if mv[name] then
			local e, o = Board.spanFrom(B, P.k, d)
			if e and P.dir ~= d then
				P.dir = d
				ev(evs, "aim", { e = e })
			elseif e then
				P.k = o
				P.dir = Board.spanFrom(B, o, d) and d or Board.OPP[d]
				ev(evs, "move", { k = o })
			else
				local j = Board.jump(B, P.k, d)
				if j then
					P.k = j
					P.dir = Board.face(B, j, d)
					ev(evs, "move", { k = j })
				else
					ev(evs, "edge")
				end
			end
			P.acc = 0
			break
		end
	end
	P.e = P.dir and Board.spanFrom(B, P.k, P.dir) or nil
	local e = P.e
	if not e then
		if inp.a or inp.b or math.abs(inp.crank or 0) > 30 then ev(evs, "refuse", { why = "none" }) end
		P.acc = 0
		return
	end

	-- B: a mark, the player's "no bridge here"; the crank refuses marked spans
	if inp.b then
		local on = Board.toggleMark(B, e)
		if on == nil then P.block[e] = 0.5; ev(evs, "refuse", { why = "planked" }) else ev(evs, "mark", { on = on }) end
	end

	-- the crank winds planks across the span, one per detent; back takes one up
	local step = Const.PRESETS[G.preset]
	-- a reversal is immediate: turning back drops the leftover of the last detent
	if (inp.crank or 0) * P.acc < 0 and math.abs(inp.crank) >= 1 then P.acc = 0 end
	P.rest = math.abs(inp.crank or 0) < 0.1 and (P.rest or 0) + dt or 0
	if P.rest > 0.6 and math.abs(P.acc) < Const.PRESETS[G.preset] * 0.25 then P.acc = 0 end
	P.acc = P.acc + (inp.crank or 0)
	-- a refused direction does not bank turn: you feel the stop at once
	if P.acc > 0 and not Board.canRaise(B, e) and P.acc >= step * 0.25 then
		P.acc = 0
		wind(G, evs, e, 1)
	elseif P.acc < 0 and B.val[e] == 0 and P.acc <= -step * 0.25 then
		P.acc = 0
		ev(evs, "refuse", { why = "empty" })
	end
	while P.acc >= step or P.acc <= -step do
		local dir = P.acc > 0 and 1 or -1
		P.acc = P.acc - dir * step
		if not wind(G, evs, e, dir) then P.acc = 0 break end
		if G.state ~= "play" then return end
	end

	-- A (docked play): one plank more; on a full span, take them all up
	if inp.a then
		if B.val[e] >= 2 then
			Board.set(B, e, 0)
			P.flash[e] = 0.35
			ev(evs, "plank", { v = 0, dir = -1, tier = 1, len = #B.edges[e].cells })
			afterChange(G, evs)
		elseif Board.canRaise(B, e) then
			wind(G, evs, e, 1)
		elseif B.val[e] > 0 then
			Board.set(B, e, 0)
			P.flash[e] = 0.35
			ev(evs, "plank", { v = 0, dir = -1, tier = 1, len = #B.edges[e].cells })
			afterChange(G, evs)
		else
			wind(G, evs, e, 1) -- refused: says why
		end
	end
end

-- how far the next plank has been wound across, -1..1, for the drawing
function Game.dialFraction(G)
	local P = G.play
	if not P then return 0 end
	return P.acc / Const.PRESETS[G.preset]
end

-- ---------------------------------------------------------------- select

local function tickSelect(G, inp, dt, evs)
	local mv = dirs(G, inp, dt)
	local tab = TABS[G.tab]
	if G.focus == "tabs" then
		G.selAcc = G.selAcc + (inp.crank or 0)
		local turn = 0
		if mv.left or G.selAcc <= -Const.SELECT_STEP * 2 then turn = -1 end
		if mv.right or G.selAcc >= Const.SELECT_STEP * 2 then turn = 1 end
		if turn ~= 0 then
			G.selAcc = 0
			local t = G.tab + turn
			if t >= 1 and t <= #TABS then G.tab = t; ev(evs, "tab", { tab = t }) else ev(evs, "edge") end
		end
		if inp.a or mv.down then
			if TABS[G.tab] == "daily" and inp.a then
				Game.start(G, evs, "daily", 0)
			else
				G.focus = "lots"
				G.selAcc = 0
				ev(evs, "focus")
			end
		elseif inp.b then
			G.state = "title"
			ev(evs, "state", { state = "title" })
		end
		return
	end
	if inp.b or (mv.up and (tab == "daily" or (type(tab) == "number" and G.lots[tab] <= 6) or (tab == "feats" and G.featCursor <= 5))) then
		G.focus = "tabs"
		G.selAcc = 0
		ev(evs, "focus")
		return
	end
	if tab == "daily" then
		if inp.a then Game.start(G, evs, "daily", 0) end
		return
	end
	if tab == "feats" then
		local n = #Const.FEATS
		local f = G.featCursor
		G.selAcc = G.selAcc + (inp.crank or 0)
		if mv.right or G.selAcc >= Const.SELECT_STEP then f = f + 1; G.selAcc = 0 end
		if mv.left or G.selAcc <= -Const.SELECT_STEP then f = f - 1; G.selAcc = 0 end
		if mv.down then f = f + 5 end
		if mv.up then f = f - 5 end
		f = math.max(1, math.min(n, f))
		if f ~= G.featCursor then G.featCursor = f; ev(evs, "lot") end
		return
	end
	local d = tab
	local count = #Districts[d].maps
	local i = G.lots[d]
	G.selAcc = G.selAcc + (inp.crank or 0)
	if mv.right or G.selAcc >= Const.SELECT_STEP then i = i + 1; G.selAcc = 0 end
	if mv.left or G.selAcc <= -Const.SELECT_STEP then i = i - 1; G.selAcc = 0 end
	if mv.down then i = i + 6 end
	if mv.up then i = i - 6 end
	i = math.max(1, math.min(count, i))
	if i ~= G.lots[d] then G.lots[d] = i; ev(evs, "lot") end
	if inp.a then
		if Game.isOpen(G, d, i) then Game.start(G, evs, d, i) else ev(evs, "locked") end
	end
end

-- ---------------------------------------------------------------- solved

function Game.ceremonyEnd(G)
	return #G.play.B.order * Const.BEAT_PLANK + Const.BEAT_FLAGS + Const.BEAT_STAMP
end

local function tickSolved(G, inp, dt, evs)
	local endT = Game.ceremonyEnd(G)
	local k = #G.play.B.order
	local before = G.t - dt
	local lit = math.min(k, math.floor(G.t / Const.BEAT_PLANK) + 1)
	local was = math.min(k, math.max(0, math.floor(before / Const.BEAT_PLANK) + 1))
	if before <= 0 then was = 0 end
	if lit > was then ev(evs, "ring", { k = lit, of = k }) end
	local fl = k * Const.BEAT_PLANK + Const.BEAT_FLAGS * 0.2
	if before < fl and G.t >= fl then ev(evs, "flags") end
	local stamp = k * Const.BEAT_PLANK + Const.BEAT_FLAGS
	if before < stamp and G.t >= stamp then ev(evs, "stamp", { flags = G.play.flags }) end
	if inp.a or inp.b then
		if G.t < endT then
			if G.t > Const.CEREMONY_MIN or inp.b then
				-- a skip still raises the flags and lands the stamp, with their sounds
				if G.t < fl then ev(evs, "flags") end
				if G.t < stamp then ev(evs, "stamp", { flags = G.play.flags }) end
				G.t = endT
			end
			return
		end
		local P = G.play
		if inp.a and P.d ~= "daily" and P.i < #Districts[P.d].maps then
			G.lots[P.d] = P.i + 1
			Game.start(G, evs, P.d, P.i + 1)
		else
			G.state, G.focus = "select", "lots"
			if P.d ~= "daily" then G.lots[P.d] = math.min(#Districts[P.d].maps, P.i + 1) end
			ev(evs, "state", { state = "select" })
		end
	end
end

-- ---------------------------------------------------------------- tick

function Game.tick(G, inp, dt)
	Game.current = G
	local evs = {}
	G.t = G.t + dt
	if G.state == "title" then
		tickDemo(G, dt)
		G.titleCrank = (G.titleCrank or 0) + math.abs(inp.crank or 0)
		if inp.any or G.titleCrank > 60 then
			G.titleCrank = 0
			G.state, G.t, G.focus = "select", 0, "lots"
			local w = -Const.REPEAT_DELAY
			G.rep = { up = w, down = w, left = w, right = w } -- the start press is not a move
			ev(evs, "state", { state = "select" })
		end
	elseif G.state == "select" then
		tickSelect(G, inp, dt, evs)
	elseif G.state == "play" then
		tickPlay(G, inp, dt, evs)
	elseif G.state == "solved" then
		tickSolved(G, inp, dt, evs)
	end
	return evs
end
