-- ui/screens.lua: the screens around the chart. Title, the select tabs, the
-- play panel, the ceremony, and the feat toast. Text budget (SKILL §9c):
-- gameplay <= 4, title <= 3, results <= 7, select <= 8.

local pd <const> = playdate
local gfx <const> = pd.graphics

Ui = {}

local W <const>, B <const> = gfx.kColorWhite, gfx.kColorBlack
local NAMES <const> = { "Shallows", "Reef", "Lagoon", "Straits", "Storm Isles" }
local SHORT <const> = { "SHALLOWS", "REEF", "LAGOON", "STRAITS", "STORM" }
local MONTHS <const> = { "JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC" }
Ui.NAMES = NAMES

local toasts = {}
local shakeT, shakeA = 0, 0

function Ui.init() end

function Ui.toast(text) toasts[#toasts + 1] = { text = text, t = 0 } end

function Ui.shake(a)
	if a <= 0 then return end
	shakeA = math.max(shakeA, a)
	shakeT = 0.25
end

function Ui.effects(dt)
	if shakeT > 0 then
		shakeT = shakeT - dt
		local a = math.max(0, math.floor(shakeA * shakeT / 0.25 + 0.5))
		pd.display.setOffset(math.random(-a, a), math.random(-a, a))
		if shakeT <= 0 then shakeA = 0; pd.display.setOffset(0, 0) end
	end
end

local function plate(x, y, w, h)
	gfx.setColor(B)
	gfx.fillRoundRect(x, y, w, h, 6)
	gfx.setColor(W)
	gfx.setLineWidth(2)
	gfx.drawRoundRect(x, y, w, h, 6)
	gfx.setLineWidth(1)
end

function Ui.drawToasts(dt, top, hold, panel)
	local t = toasts[1]
	if not t or hold then return end
	t.t = t.t + dt
	if panel then
		-- the ceremony owns the chart: the feat lands in the panel, over "A next",
		-- below the pennant row (which ends at y 170)
		local x = Const.PANEL_X + 3
		local f = Art.fonts.small
		plate(x, 176, 88, 54)
		Art.flag(x + 8, 196, true, 14)
		local words, lines = {}, { "" }
		for w in t.text:gmatch("%S+") do
			local try = lines[#lines] == "" and w or (lines[#lines] .. " " .. w)
			if f:getTextWidth(try) > 80 and lines[#lines] ~= "" then lines[#lines + 1] = w else lines[#lines] = try end
		end
		for k, line in ipairs(lines) do Art.text(line, x + 44, 198 + (k - 1) * 14, f, "center") end
		if t.t > 2.7 then table.remove(toasts, 1) end
		return
	end
	local y
	if top then
		y = 6
		if t.t < 0.25 then y = -28 + 34 * t.t / 0.25 end
		if t.t > 2.4 then y = 6 - (t.t - 2.4) * 120 end
	else
		y = 210
		if t.t < 0.25 then y = 240 - 30 * t.t / 0.25 end
		if t.t > 2.4 then y = 210 + (t.t - 2.4) * 120 end
	end
	y = math.floor(y)
	if y > -20 and y < 236 then
		local x = top and 8 or 60
		plate(x, y - 2, top and 290 or 280, 28)
		Art.flag(x + 12, y + 21, true, 18)
		Art.text(t.text, x + 30, y + 4, Art.fonts.bold)
	end
	if t.t > 2.7 then table.remove(toasts, 1) end
end

-- ------------------------------------------------------------------ title

function Ui.title(G)
	local t = G.t
	Art.titleImg:draw(0, 0)
	-- the attract: a real chart on the right gets its bridges, plank by plank
	local D = G.demo
	local Bd = D.B
	local L = Art.layout(Bd, Bd.w <= 7 and 22 or 18, 196, 14, 200, 212)
	local S = Board.states(Bd)
	for e = 1, #Bd.edges do
		if Bd.val[e] > 0 then Art.span(Bd, L, e, Bd.val[e], nil) end
	end
	if D.last and D.lastT < 0.45 and Bd.val[D.last] > 0 then
		-- the plank going down now grows across
		local v = Bd.val[D.last]
		Art.span(Bd, L, D.last, v - 1, math.min(1, D.lastT / 0.3))
	end
	for k, I in ipairs(Bd.isl) do
		local cx, cy = Art.centre(L, I.r, I.c)
		Art.island(cx, cy, L.cs, I.n, S.isl[k] == "ok" and "ok" or "open", false, t)
	end
	if (t * 1.5) % 2 < 1.4 then
		gfx.setColor(B)
		gfx.fillRect(16, 204, 94, 22)
		Art.text("press A", 24, 207, Art.fonts.bold)
	end
end

-- ------------------------------------------------------------------ select

local function tabs(G)
	for k, kind in ipairs(Game.TABS) do
		local x = 28 + (k - 1) * 57
		local on = k == G.tab
		if on then
			gfx.setColor(W)
			if G.focus == "tabs" and (G.t * 3) % 2 < 1.5 then gfx.setLineWidth(2) end
			gfx.drawRoundRect(x - 24, 1, 48, 33, 6)
			gfx.setLineWidth(1)
		end
		Art.tabIcon(kind, x, 16, on)
	end
	gfx.setColor(W)
	gfx.drawLine(0, 37, 400, 37)
end

local function seaBar(G, d, x, y, w)
	local count = #Districts[d].maps
	local got = 0
	for i = 1, count do
		local r = Game.record(G, d, i)
		if r then got = got + r.s end
	end
	Art.flag(x + 2, y + 14, got > 0, 14)
	gfx.setColor(W)
	gfx.drawRect(x + 18, y + 2, w - 18, 12)
	if got > 0 then gfx.fillRect(x + 20, y + 4, math.floor((w - 22) * got / (count * 3)), 8) end
end

local function lotsGrid(G, d)
	local count = #Districts[d].maps
	local sel = G.lots[d]
	for i = 1, count do
		local col, row = (i - 1) % 6, (i - 1) // 6
		local x, y = 12 + col * 34, 46 + row * 34
		local r = Game.record(G, d, i)
		gfx.setColor(W)
		local f = Art.fonts.bold
		if r then
			gfx.fillCircleAtPoint(x + 15, y + 15, 15)
			Art.text(tostring(i), x + 15, y + 8, f, "center", true)
			gfx.setColor(B)
			for s = 1, r.s do gfx.fillRect(x + 7 + (s - 1) * 6, y + 24, 4, 3) end
			gfx.setColor(W)
		elseif Game.isOpen(G, d, i) then
			gfx.setLineWidth(2)
			gfx.drawCircleAtPoint(x + 15, y + 15, 14)
			gfx.setLineWidth(1)
			Art.text(tostring(i), x + 15, y + 8, f, "center")
		else
			gfx.setPattern(Art.DARK)
			gfx.fillCircleAtPoint(x + 15, y + 15, 14)
			gfx.setColor(W)
		end
		if Game.inProgress(G, d, i) and not r then gfx.fillRect(x + 12, y + 25, 7, 3) end
		if i == sel and G.focus == "lots" then
			gfx.setLineWidth(3)
			gfx.drawCircleAtPoint(x + 15, y + 15, 18 + math.floor(math.sin(G.t * 6) + 1))
			gfx.setLineWidth(1)
		end
	end
end

local function lotPanel(G, d)
	local i = G.lots[d]
	local x = 226
	Art.text(NAMES[d], x, 44, Art.fonts.mid)
	local p = Districts[d].maps[i]
	Art.text("No. " .. i, x, 72, Art.fonts.big)
	local r = Game.record(G, d, i)
	for s = 1, 3 do Art.flag(x + 4 + (s - 1) * 20, 130, r and r.s >= s, 16) end
	if Game.inProgress(G, d, i) then
		Art.text("unfinished", x, 138, Art.fonts.bold)
	elseif r then
		Art.text("best " .. Art.clock(r.t), x, 138, Art.fonts.bold)
	elseif not Game.isOpen(G, d, i) then
		Art.text("locked", x, 138, Art.fonts.bold)
	end
	Art.text("par " .. Art.clock(p.par), x, 156, Art.fonts.bold)
	if Game.isOpen(G, d, i) then
		local cs = math.max(4, math.min(8, 66 // p.w))
		Art.miniMap(p, 396 - p.w * cs, 104 - p.h * cs // 2, cs, r ~= nil)
	end
	Art.text(Game.solvedIn(G, d) .. "/" .. #Districts[d].maps, 396, 180, Art.fonts.bold, "right")
	seaBar(G, d, x, 196, 170)
end

local function dailyPanel(G)
	local p = Game.dailyMap(G)
	local done = Game.dailyDone(G)
	local Dt = G.date
	local label = Dt and (Dt.day .. " " .. MONTHS[Dt.month]) or "TODAY"
	Art.text("Daily chart", 20, 48, Art.fonts.mid)
	Art.text(label, 20, 78, Art.fonts.big)
	local s = G.save.daily
	local streak = (s.last == G.day or s.last == G.day - 1) and s.streak or 0
	Art.text("streak " .. streak, 20, 124, Art.fonts.bold)
	if s.best > 0 then Art.text("best " .. Art.clock(s.best), 20, 144, Art.fonts.bold) end
	if done then
		Art.text("joined today", 20, 200, Art.fonts.bold)
	elseif (G.t * 1.5) % 2 < 1.4 then
		Art.text("A to sail out", 20, 200, Art.fonts.bold)
	end
	local cs = math.floor(math.min(180 / p.w, 170 / p.h))
	Art.miniMap(p, 296 - p.w * cs // 2, 138 - p.h * cs // 2, cs, done)
end

Ui.FEAT_W = 136

local function featsPanel(G)
	local got = 0
	for _, f in ipairs(Const.FEATS) do if G.save.feats[f.id] then got = got + 1 end end
	Art.text("Feats", 20, 44, Art.fonts.mid)
	Art.text(got .. "/" .. #Const.FEATS, 380, 50, Art.fonts.bold, "right")
	for k, f in ipairs(Const.FEATS) do
		local col, row = (k - 1) % 5, (k - 1) // 5
		local x, y = 40 + col * 44, 96 + row * 44
		local on = G.save.feats[f.id]
		gfx.setColor(W)
		if on then
			gfx.fillCircleAtPoint(x, y, 16)
			gfx.setColor(B)
			gfx.fillRect(x - 4, y - 8, 2, 16)
			gfx.fillTriangle(x - 2, y - 8, x - 2, y, x + 8, y - 4)
		else
			gfx.drawCircleAtPoint(x, y, 16)
			Art.flag(x - 4, y + 8, false, 16)
		end
		if k == G.featCursor and G.focus == "lots" then
			gfx.setColor(W)
			gfx.setLineWidth(2)
			gfx.drawCircleAtPoint(x, y, 20 + math.floor(math.sin(G.t * 6) + 1))
			gfx.setLineWidth(1)
		end
	end
	local f = Const.FEATS[G.featCursor]
	-- the name gets two lines when it does not fit the 136 px beside the grid
	local nf = Art.fonts.bold
	local name1, name2 = f.name, nil
	if nf:getTextWidth(f.name) > Ui.FEAT_W then
		local sp = f.name:find(" ")
		name1, name2 = f.name:sub(1, sp - 1), f.name:sub(sp + 1)
	end
	Art.text(name1, 260, 96, nf)
	local dy = 0
	if name2 then Art.text(name2, 260, 112, nf); dy = 16 end
	Art.text(f.how, 260, 116 + dy, Art.fonts.small)
	if G.save.feats[f.id] then Art.text("earned", 260, 140 + dy, Art.fonts.small)
	else
		local cur, goal = Game.featProgress(G, f.id)
		if cur then
			Art.text(cur .. " / " .. goal, 260, 140 + dy, Art.fonts.small)
			gfx.setColor(W)
			gfx.drawRect(260, 158 + dy, 120, 8)
			gfx.fillRect(262, 160 + dy, math.floor(116 * cur / goal), 4)
		end
	end
end

function Ui.select(G)
	Art.sea(0, 214, 220, 240, G.t, 30)
	tabs(G)
	local tab = Game.TABS[G.tab]
	if tab == "daily" then dailyPanel(G)
	elseif tab == "feats" then featsPanel(G)
	else
		lotsGrid(G, tab)
		lotPanel(G, tab)
	end
end

-- ------------------------------------------------------------------ play

-- what is wrong, in words
function Ui.problem(Bd, S)
	for k = 1, #Bd.isl do if S.isl[k] == "over" then return "too many bridges" end end
	if next(S.sealed) then return "cut off from the rest" end
	return nil
end

-- why the crank stopped, in words, for a moment after a refusal
local WHY <const> = { cross = "a bridge is in the way", full = "that island is full",
	max = "two planks at most", mark = "you marked it: no bridge", empty = "no plank to take up",
	none = "no gap that way", planked = "take the planks up first" }

function Ui.play(G, dt)
	local P = G.play
	local Bd = P.B
	local t = G.t
	local dial = Game.dialFraction(G)
	Art.board(P, t, dial)

	local x = Const.PANEL_X
	gfx.setColor(B)
	gfx.fillRect(x, 0, 400 - x, 240)
	gfx.setColor(W)
	gfx.drawLine(x, 0, x, 240)
	-- the winch turns with the crank; a coil of rope per plank down
	P.winchA = ((P.winchA or 0) + (P.crankShown or 0)) % 360
	Art.winch(x + 47, 44, 24, P.winchA, Board.planks(Bd) // 4)
	local owed = Board.owed(Bd)
	Art.text(tostring(owed), x + 47, 92, Art.fonts.big, "center")
	Art.text(owed == 1 and "plank to go" or "planks to go", x + 47, 120, Art.fonts.small, "center")
	-- a mistake or a refusal says why, on a white plate
	local msg = (P.whyT and P.whyT > 0 and WHY[P.why]) or (Game.settled(P) and Ui.problem(Bd, P.S))
	if msg then
		local f = Art.fonts.small
		local lines = {}
		for word in msg:gmatch("%S+") do
			if #lines == 0 or f:getTextWidth(lines[#lines] .. " " .. word) > 82 then lines[#lines + 1] = word
			else lines[#lines] = lines[#lines] .. " " .. word end
		end
		local h = #lines * 14 + 8
		gfx.setColor(W)
		gfx.fillRoundRect(x + 3, 140, 88, h, 4)
		for k, line in ipairs(lines) do Art.text(line, x + 47, 144 + (k - 1) * 14, f, "center", true) end
	end
	local label = P.d == "daily" and "DAILY" or (SHORT[P.d] .. " " .. P.i)
	Art.text(label, 396, 196, Art.fonts.small, "right")
	Art.text(Art.clock(P.time), 396, 212, Art.fonts.bold, "right")
	if P.coach then
		local lines = Ui.COACH[P.coach]
		plate(8, 168, 290, 66)
		for k, line in ipairs(lines) do Art.text(line, 18, 174 + (k - 1) * 19, Art.fonts.small) end
	end
	if P.confirm then
		plate(60, 86, 200, 68)
		Art.text("Take every plank up?", 160, 96, Art.fonts.bold, "center")
		Art.text("A clear   B keep", 160, 124, Art.fonts.bold, "center")
	end
end

-- coach plates on the first Shallows maps: three short lines each
Ui.COACH = {
	{ "Turn the crank: a plank winds across", "the marked gap. Back takes it up.", "An island's number = its bridges." },
	{ "D-pad: point at a gap, press again", "to cross to the next island.", "Two planks at most; never crossing." },
	{ "All islands must join into one chain.", "B marks a gap: no bridge. A: plank.", "Menu: hint, restart, leave." },
}

-- ------------------------------------------------------------------ solved

function Ui.solved(G)
	local P = G.play
	local Bd = P.B
	local t = G.t
	local beat = Const.BEAT_PLANK
	local L = Art.layout(Bd)
	Art.sea(0, 0, Const.PANEL_X - 2, 240, t, 22)
	local k = #Bd.order
	for e = 1, #Bd.edges do if Bd.val[e] > 0 then Art.span(Bd, L, e, Bd.val[e], nil) end end
	-- the bridges ring in the order the proof laid them: a ring runs along each
	for j, e in ipairs(Bd.order) do
		local at = (j - 1) * beat
		if t >= at and t < at + beat * 3 then
			local E = Bd.edges[e]
			local f = (t - at) / (beat * 3)
			local I, J = Bd.isl[E.a], Bd.isl[E.b]
			local ax, ay = Art.centre(L, I.r, I.c)
			local bx, by = Art.centre(L, J.r, J.c)
			gfx.setColor(W)
			gfx.fillCircleAtPoint(math.floor(ax + (bx - ax) * f), math.floor(ay + (by - ay) * f), 4)
		end
	end
	local flags = t > k * beat + Const.BEAT_FLAGS * 0.2
	for _, I in ipairs(Bd.isl) do
		local cx, cy = Art.centre(L, I.r, I.c)
		Art.island(cx, cy, L.cs, I.n, "ok", false, t)
		if flags then
			local R = L.cs // 2
			Art.flag(cx + R * 2 // 3, cy - R * 2 // 3, true, math.max(8, R - 2))
		end
	end
	-- the stamp: ALL JOINED, the map's name, the time and flags
	local st = t - k * beat - Const.BEAT_FLAGS
	local x = Const.PANEL_X
	gfx.setColor(B)
	gfx.fillRect(x, 0, 400 - x, 240)
	gfx.setColor(W)
	gfx.drawLine(x, 0, x, 240)
	if st <= 0 then
		-- the winch runs the last planks home until the stamp lands
		Art.winch(x + 47, 64, 26, (t * 540) % 360, 5)
	end
	if st > 0 then
		local drop = math.max(0, 1 - st / 0.2)
		Art.text("JOINED", x + 47, 22 - math.floor(drop * 20), Art.fonts.mid, "center")
		gfx.fillRect(x + 8, 56, 78, 2)
		local name = Art.mapName(Bd.p, P.i)
		local sp = name:find(" ")
		Art.text(name:sub(1, sp - 1), x + 47, 62, Art.fonts.small, "center")
		Art.text(name:sub(sp + 1), x + 47, 76, Art.fonts.small, "center")
	end
	if st > 0.25 then
		Art.text(Art.clock(P.secs or P.time), x + 47, 96, Art.fonts.big, "center")
		Art.text("par " .. Art.clock(Bd.p.par), x + 47, 126, Art.fonts.small, "center")
	end
	for s = 1, 3 do
		if st > 0.45 + (s - 1) * 0.18 then Art.flag(x + 16 + (s - 1) * 24, 168, s <= P.flags, 20) end
	end
	if st > 1 then
		if P.newBest then Art.text("new best", x + 47, 188, Art.fonts.small, "center") end
		if (t * 1.5) % 2 < 1.4 then
			local more = P.d ~= "daily" and P.i < #Districts[P.d].maps
			Art.text(more and "A next" or "A done", x + 47, 214, Art.fonts.bold, "center")
		end
	end
end
