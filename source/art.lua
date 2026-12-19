-- art.lua: drawing the archipelago at night. The sea is black with a few
-- drifting wave dashes; an island still owed bridges is a bright white disc
-- with a black number; a full island goes quiet (a white ring, its number in
-- white). Bridges are white planks with railings and cross ties, wound across
-- by the crank. Board geometry lives in Art.layout and nowhere else.

local pd <const> = playdate
local gfx <const> = pd.graphics

Art = {}

local W <const>, B <const> = gfx.kColorWhite, gfx.kColorBlack
-- 1 bits are white
local GREY <const> = { 0xAA, 0x55, 0xAA, 0x55, 0xAA, 0x55, 0xAA, 0x55 }
local DARK <const> = { 0x88, 0x00, 0x22, 0x00, 0x88, 0x00, 0x22, 0x00 }
local HATCH <const> = { 0x88, 0x44, 0x22, 0x11, 0x88, 0x44, 0x22, 0x11 }
local SAND <const> = { 0xFF, 0xBB, 0xFF, 0xEE, 0xFF, 0xBB, 0xFF, 0xEE }
Art.GREY, Art.DARK, Art.HATCH, Art.SAND = GREY, DARK, HATCH, SAND

Art.fonts = {}
function Art.init()
	Art.fonts.big = gfx.font.new("fonts/Roobert-24-Medium")
	Art.fonts.mid = gfx.font.new("fonts/Roobert-20-Medium")
	Art.fonts.bold = gfx.font.new("fonts/Roobert-11-Bold")
	Art.fonts.small = gfx.font.new("fonts/Roobert-10-Bold")
	Art.fonts.tiny = gfx.font.new("fonts/Nontendo-Bold")
	Art.titleImg = gfx.image.new("images/title")
end

-- white text, left/center/right aligned (black = true for black)
function Art.text(s, x, y, font, align, black)
	font = font or Art.fonts.bold
	gfx.setImageDrawMode(black and gfx.kDrawModeFillBlack or gfx.kDrawModeFillWhite)
	local w = font:getTextWidth(s)
	if align == "center" then x = x - w // 2 elseif align == "right" then x = x - w end
	font:drawText(s, x, y)
	gfx.setImageDrawMode(gfx.kDrawModeCopy)
	return w
end

function Art.clock(secs)
	secs = math.floor(secs)
	return string.format("%d:%02d", secs // 60, secs % 60)
end

-- ------------------------------------------------------------------ layout

-- the chart's cell size and origin inside a box (default: left of the panel)
function Art.layout(Bd, cs, left, top, width, height)
	width, height = width or Const.PANEL_X, height or 240
	cs = cs or Const.CELL[Bd.w] or math.min(width // Bd.w, height // Bd.h)
	local x0 = (left or 0) + (width - Bd.w * cs) // 2
	local y0 = (top or 0) + (height - Bd.h * cs) // 2
	return { cs = cs, x0 = x0, y0 = y0, w = Bd.w * cs, h = Bd.h * cs }
end

function Art.centre(L, r, c) return L.x0 + (c - 1) * L.cs + L.cs // 2, L.y0 + (r - 1) * L.cs + L.cs // 2 end

-- ------------------------------------------------------------------ sea

local WAVES = {}
for i = 1, 70 do WAVES[i] = { (i * 97) % 400, (i * 53 + i * i) % 240, 3 + i % 4, 6 + (i * 7) % 11 } end

function Art.sea(x0, y0, x1, y1, t, count)
	gfx.setColor(W)
	for i = 1, count or 46 do
		local w = WAVES[i]
		local x = math.floor(w[1] + t * w[4]) % 400
		local y = w[2]
		if x >= x0 and x + w[3] < x1 and y >= y0 and y < y1 then
			gfx.drawLine(x, y, x + w[3], y)
			gfx.drawPixel(x + w[3] + 1, y - 1)
		end
	end
end

-- ------------------------------------------------------------------ bridges

-- one plank from (ax,ay) to (bx,by): a white deck with black ties between two
-- white railings. half: the deck's half-width.
local function plank(ax, ay, bx, by, horiz, half, ghost)
	gfx.setColor(W)
	if ghost then
		-- still being wound: rails only, the deck goes down when the detent lands
		if horiz then
			if bx < ax then ax, bx = bx, ax end
			if bx - ax < 1 then return end
			gfx.drawLine(ax, ay - half, bx, ay - half); gfx.drawLine(ax, ay + half, bx, ay + half)
			gfx.drawLine(bx, ay - half, bx, ay + half)
		else
			if by < ay then ay, by = by, ay end
			if by - ay < 1 then return end
			gfx.drawLine(ax - half, ay, ax - half, by); gfx.drawLine(ax + half, ay, ax + half, by)
			gfx.drawLine(ax - half, by, ax + half, by)
		end
		return
	end
	if horiz then
		if bx < ax then ax, bx = bx, ax end
		if bx - ax < 1 then return end
		gfx.fillRect(ax, ay - half, bx - ax, 2 * half + 1)
		gfx.setColor(B)
		for x = ax + 2, bx - 1, 4 do gfx.drawLine(x, ay - half + 2, x, ay + half - 2) end
	else
		if by < ay then ay, by = by, ay end
		if by - ay < 1 then return end
		gfx.fillRect(ax - half, ay, 2 * half + 1, by - ay)
		gfx.setColor(B)
		for y = ay + 2, by - 1, 4 do gfx.drawLine(ax - half + 2, y, ax + half - 2, y) end
	end
	gfx.setColor(W)
end

-- the planks of one span: v whole planks, and the next one `grow` (0..1) of
-- the way across from island a (negative: the top plank being taken up)
function Art.span(Bd, L, e, v, grow)
	local E = Bd.edges[e]
	local I, J = Bd.isl[E.a], Bd.isl[E.b]
	local ax, ay = Art.centre(L, I.r, I.c)
	local bx, by = Art.centre(L, J.r, J.c)
	local R = L.cs // 2 - 1
	local half = L.cs >= 26 and 3 or 2
	local gap = half + 2
	local function draw(k, of, frac)
		local o = (of == 2) and ((k == 1) and -gap or gap) or 0
		local ghost = frac < 1
		if E.horiz then
			local x0, x1 = ax + R, bx - R
			plank(x0, ay + o, x0 + math.floor((x1 - x0) * frac), ay + o, true, half, ghost)
		else
			local y0, y1 = ay + R, by - R
			plank(ax + o, y0, ax + o, y0 + math.floor((y1 - y0) * frac), false, half, ghost)
		end
	end
	local shown = v
	if grow and grow > 0 and v < 2 then
		for k = 1, v do draw(k, v + 1, 1) end
		draw(v + 1, v + 1, grow)
	elseif grow and grow < 0 and v > 0 then
		for k = 1, v - 1 do draw(k, v, 1) end
		draw(v, v, 1 + grow)
	else
		for k = 1, shown do draw(k, shown, 1) end
	end
end

-- the player's "no bridge here": a small x in the middle of the span
function Art.mark(Bd, L, e)
	local E = Bd.edges[e]
	local cx = L.x0 + math.floor((E.mc - 1) * L.cs) + L.cs // 2
	local cy = L.y0 + math.floor((E.mr - 1) * L.cs) + L.cs // 2
	gfx.setColor(B)
	gfx.fillCircleAtPoint(cx, cy, 8)
	gfx.setColor(W)
	gfx.setLineWidth(2)
	gfx.drawLine(cx - 5, cy - 5, cx + 5, cy + 5)
	gfx.drawLine(cx - 5, cy + 5, cx + 5, cy - 5)
	gfx.setLineWidth(1)
end

-- the crank's span: a dashed channel along both sides and an arrowhead at the
-- far island, so the eye knows where the next plank will go
function Art.channel(Bd, L, e, fromK, t)
	local E = Bd.edges[e]
	local I, J = Bd.isl[E.a], Bd.isl[E.b]
	if fromK == E.b then I, J = J, I end
	local ax, ay = Art.centre(L, I.r, I.c)
	local bx, by = Art.centre(L, J.r, J.c)
	local R = L.cs // 2 + 1
	local off = L.cs // 2 - 2
	local ph = math.floor(t * 12) % 6
	gfx.setColor(W)
	gfx.setLineWidth(2)
	if E.horiz then
		local s = bx > ax and 1 or -1
		local x0, x1 = ax + s * R, bx - s * R
		for x = x0 + s * ph, x1 - s * 3, s * 6 do
			gfx.drawLine(x, ay - off, x + s * 2, ay - off)
			gfx.drawLine(x, ay + off, x + s * 2, ay + off)
		end
		gfx.fillTriangle(x1, ay, x1 - s * 5, ay - 4, x1 - s * 5, ay + 4)
	else
		local s = by > ay and 1 or -1
		local y0, y1 = ay + s * R, by - s * R
		for y = y0 + s * ph, y1 - s * 3, s * 6 do
			gfx.drawLine(ax - off, y, ax - off, y + s * 2)
			gfx.drawLine(ax + off, y, ax + off, y + s * 2)
		end
		gfx.fillTriangle(ax, y1, ax - 4, y1 - s * 5, ax + 4, y1 - s * 5)
	end
	gfx.setLineWidth(1)
end

-- ------------------------------------------------------------------ islands

-- state: "open" (a bright disc, owed planks), "ok" (full: a quiet ring),
-- "sealed" (full but cut off from the rest: hatched), "over" (more than its
-- number: hatched)
function Art.island(cx, cy, cs, n, state, blink, t)
	local R = cs // 2 - 1
	local f = cs >= 30 and Art.fonts.mid or (cs >= 24 and Art.fonts.bold or Art.fonts.small)
	gfx.setColor(B)
	gfx.fillCircleAtPoint(cx, cy, R + 2)
	local bad = state == "sealed" or state == "over"
	if bad and (t * 4) % 2 < 1.3 then
		gfx.setPattern(HATCH)
		gfx.fillCircleAtPoint(cx, cy, R)
		gfx.setColor(W)
		gfx.setLineWidth(2)
		gfx.drawCircleAtPoint(cx, cy, R)
		gfx.setLineWidth(1)
		gfx.setColor(B)
		gfx.fillCircleAtPoint(cx, cy, R // 2 + 2)
		Art.text(tostring(n), cx, cy - f:getHeight() // 2, f, "center")
	elseif state == "ok" then
		gfx.setColor(W)
		gfx.setLineWidth(2)
		gfx.drawCircleAtPoint(cx, cy, R)
		gfx.setLineWidth(1)
		Art.text(tostring(n), cx, cy - f:getHeight() // 2, f, "center")
	else
		-- a sandy beach rim on islands big enough to show it
		if cs >= 26 then
			gfx.setPattern(SAND)
			gfx.fillCircleAtPoint(cx, cy, R)
			gfx.setColor(W)
			gfx.fillCircleAtPoint(cx, cy, R - 2)
		else
			gfx.setColor(W)
			gfx.fillCircleAtPoint(cx, cy, R)
		end
		Art.text(tostring(n), cx, cy - f:getHeight() // 2 + 1, f, "center", true)
	end
	if blink and (t * 8) % 2 < 1 then
		gfx.setColor(W)
		gfx.setLineWidth(2)
		gfx.drawCircleAtPoint(cx, cy, R + 4)
		gfx.setLineWidth(1)
	end
end

-- the whole chart in play: sea, planks (with the one being wound), marks,
-- the crank's channel, islands, cursor ring and blinks
function Art.board(P, t, frac)
	local Bd = P.B
	local L = P.coach and Art.layout(Bd, 22, 0, 0, Const.PANEL_X, 162) or Art.layout(Bd)
	P.L = L
	Art.sea(0, 0, Const.PANEL_X - 2, 240, t, 22)
	local S = P.S
	for e = 1, #Bd.edges do
		local grow = nil
		if e == P.e and frac ~= 0 then
			if frac > 0 and Board.canRaise(Bd, e) then grow = math.min(0.95, frac)
			elseif frac < 0 and Bd.val[e] > 0 then grow = math.max(-0.95, frac) end
		end
		local v = Bd.val[e]
		if v > 0 or grow then
			if not (P.block[e] and (t * 8) % 2 < 1) then Art.span(Bd, L, e, v, grow) end
		end
		if Bd.mark[e] and not (P.block[e] and (t * 8) % 2 < 1) then Art.mark(Bd, L, e) end
		if P.flash[e] and v > 0 then
			-- a fresh plank glints: a white ring at both ends
			local E = Bd.edges[e]
			for _, k in ipairs({ E.a, E.b }) do
				local I = Bd.isl[k]
				local cx, cy = Art.centre(L, I.r, I.c)
				gfx.setColor(W)
				gfx.drawCircleAtPoint(cx, cy, L.cs // 2 + 2 + math.floor((0.35 - math.min(0.35, P.flash[e])) * 20))
			end
		end
	end
	if P.e and not P.confirm then Art.channel(Bd, L, P.e, P.k, t) end
	local quiet = not Game.settled(P)
	for k, I in ipairs(Bd.isl) do
		local cx, cy = Art.centre(L, I.r, I.c)
		local st = S.isl[k]
		if S.sealed[k] then st = "sealed" end
		if quiet and (st == "sealed" or st == "over") then st = (st == "over") and "open" or "ok" end
		Art.island(cx, cy, L.cs, I.n, st, P.blockIsl[k], t)
	end
	-- the cursor: a thick ring that breathes
	local I = Bd.isl[P.k]
	local cx, cy = Art.centre(L, I.r, I.c)
	gfx.setColor(W)
	gfx.setLineWidth(3)
	gfx.drawCircleAtPoint(cx, cy, L.cs // 2 + 4 + math.floor(math.sin(t * 6) + 1))
	gfx.setLineWidth(1)
	return L
end

-- ------------------------------------------------------------------ panel

-- the winch: a drum that turns with the crank, rope wound on it
function Art.winch(x, y, r, angle, rope)
	gfx.setColor(W)
	gfx.setLineWidth(3)
	gfx.drawCircleAtPoint(x, y, r)
	gfx.setLineWidth(1)
	-- spokes
	for k = 0, 3 do
		local a = math.rad(angle + k * 90)
		gfx.drawLine(x, y, x + math.floor(math.cos(a) * (r - 3)), y + math.floor(math.sin(a) * (r - 3)))
	end
	gfx.fillCircleAtPoint(x, y, r // 4)
	-- the handle
	local a = math.rad(angle)
	local hx, hy = x + math.floor(math.cos(a) * (r + 6)), y + math.floor(math.sin(a) * (r + 6))
	gfx.setLineWidth(3)
	gfx.drawLine(x, y, hx, hy)
	gfx.setLineWidth(1)
	gfx.fillCircleAtPoint(hx, hy, 4)
	-- rope coils under the drum, one per plank down (capped)
	for k = 0, math.min(5, rope) - 1 do
		gfx.drawLine(x - r + 4, y + r + 5 + k * 3, x + r - 4, y + r + 5 + k * 3)
	end
end

-- a pennant on a pole: the rating (up = earned)
function Art.flag(x, y, up, size)
	size = size or 18
	gfx.setColor(W)
	gfx.fillRect(x, y - size, 2, size + 2)
	if up then
		gfx.fillTriangle(x + 2, y - size, x + 2, y - size + size // 2, x + 2 + size * 2 // 3, y - size + size // 4)
	else
		gfx.drawTriangle(x + 2, y - size, x + 2, y - size + size // 2, x + 2 + size * 2 // 3, y - size + size // 4)
	end
end

-- tab icons: a calendar, the five seas, a medal
function Art.tabIcon(kind, x, y, on)
	gfx.setColor(W)
	if on then
		gfx.fillCircleAtPoint(x, y + 1, 13)
		gfx.setColor(B)
	end
	if kind == "daily" then
		gfx.drawRect(x - 8, y - 6, 16, 15)
		gfx.fillRect(x - 8, y - 6, 16, 4)
		gfx.fillRect(x - 3, y + 1, 6, 5)
		gfx.fillRect(x - 5, y - 9, 2, 4); gfx.fillRect(x + 3, y - 9, 2, 4)
	elseif kind == "feats" then
		gfx.drawCircleAtPoint(x, y + 2, 7)
		gfx.fillTriangle(x - 5, y - 9, x - 1, y - 9, x - 3, y - 3)
		gfx.fillTriangle(x + 1, y - 9, x + 5, y - 9, x + 3, y - 3)
		gfx.fillCircleAtPoint(x, y + 2, 3)
	elseif kind == 1 then
		-- Shallows: two islands, one plank
		gfx.fillCircleAtPoint(x - 6, y + 1, 4); gfx.fillCircleAtPoint(x + 6, y + 1, 4)
		gfx.fillRect(x - 3, y, 6, 3)
	elseif kind == 2 then
		-- Reef: a branching coral
		gfx.fillRect(x - 1, y - 2, 3, 11)
		gfx.fillRect(x - 7, y - 6, 3, 8); gfx.fillRect(x - 7, y + 1, 8, 3)
		gfx.fillRect(x + 5, y - 8, 3, 9); gfx.fillRect(x + 1, y - 1, 7, 3)
	elseif kind == 3 then
		-- Lagoon: a palm on a sand bar
		gfx.fillRect(x - 10, y + 6, 20, 3)
		gfx.fillRect(x, y - 5, 2, 11)
		gfx.fillTriangle(x + 1, y - 7, x - 9, y - 2, x - 3, y - 8)
		gfx.fillTriangle(x + 1, y - 7, x + 10, y - 2, x + 4, y - 9)
	elseif kind == 4 then
		-- Straits: two cliffs, a gap
		gfx.fillTriangle(x - 11, y + 8, x - 3, y + 8, x - 5, y - 8)
		gfx.fillTriangle(x + 11, y + 8, x + 3, y + 8, x + 5, y - 8)
		gfx.drawLine(x - 4, y - 2, x + 4, y - 2)
	elseif kind == 5 then
		-- Storm Isles: a bolt
		gfx.fillTriangle(x + 3, y - 10, x - 6, y + 2, x + 1, y + 1)
		gfx.fillTriangle(x - 1, y - 1, x + 6, y - 2, x - 4, y + 10)
	end
	gfx.setColor(W)
end

-- a chart drawn small: islands as dots, bridges as lines when solved
function Art.miniMap(p, x0, y0, cs, solved)
	local Bd = Board.new(p)
	local L = { cs = cs, x0 = x0, y0 = y0, w = Bd.w * cs, h = Bd.h * cs }
	gfx.setColor(W)
	gfx.drawRect(x0 - 3, y0 - 3, L.w + 6, L.h + 6)
	if solved then
		for e, E in ipairs(Bd.edges) do
			if Bd.sol[e] > 0 then
				local I, J = Bd.isl[E.a], Bd.isl[E.b]
				local ax, ay = Art.centre(L, I.r, I.c)
				local bx, by = Art.centre(L, J.r, J.c)
				gfx.setLineWidth(Bd.sol[e])
				gfx.drawLine(ax, ay, bx, by)
				gfx.setLineWidth(1)
			end
		end
	end
	for _, I in ipairs(Bd.isl) do
		local cx, cy = Art.centre(L, I.r, I.c)
		gfx.fillCircleAtPoint(cx, cy, math.max(2, cs // 2 - 1))
	end
	return L
end

-- every map gets a name, the same one every time
local ADJ <const> = { "Gull", "Salt", "Cormorant", "Driftwood", "Lantern", "Coral", "Kelp", "Heron",
	"Pelican", "Tern", "Oyster", "Cockle", "Whelk", "Seal", "Puffin", "Mangrove", "Ember" }
local NOUN <const> = { "Reach", "Keys", "Shoals", "Isles", "Holm", "Skerries", "Cays", "Rocks",
	"Atoll", "Sound", "Point", "Bar", "Banks", "Chain" }
function Art.mapName(p, salt)
	local h = (p.grade * 31 + #p.order * 7 + (salt or 0) * 13 + p.w * 17)
	for k = 1, #p.cells, 5 do h = (h * 33 + p.cells:byte(k)) % 1000003 end
	return ADJ[h % #ADJ + 1] .. " " .. NOUN[(h // #ADJ) % #NOUN + 1]
end
