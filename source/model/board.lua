-- model/board.lua: the rules of one chart. Plain Lua, no playdate.
--
-- Cells are row-major, 1-based: cell = (r - 1) * w + c. An island carries a
-- number: exactly that many bridges end on it. A span is a straight run of
-- water between two islands that see each other along a row or column; it
-- holds 0, 1 or 2 bridges. Bridges never cross. The goal: every number met
-- and every island one network.
--
-- The crank winds planks across the cursor's span, one per detent. It refuses
-- a third plank, a plank across another bridge, and a plank an island has no
-- room for: those are bookkeeping. Where the bridges go is the puzzle.

Board = {}

function Board.new(p)
	local w, h = p.w, p.h
	local B = { w = w, h = h, p = p, isl = {}, at = {}, edges = {}, of = {}, cross = {}, val = {}, mark = {}, sol = {}, order = {} }
	for i = 1, w * h do
		local n = tonumber(p.cells:sub(i, i))
		if n then
			local k = #B.isl + 1
			local r, c = (i - 1) // w + 1, (i - 1) % w + 1
			B.isl[k] = { cell = i, r = r, c = c, n = n }
			B.at[i] = k
			B.of[k] = {}
		end
	end
	-- spans: from each island, the nearest island to the right and below
	for k, I in ipairs(B.isl) do
		for _, d in ipairs({ { 0, 1, true }, { 1, 0, false } }) do
			local r, c, cells = I.r + d[1], I.c + d[2], {}
			while r <= h and c <= w and not B.at[(r - 1) * w + c] do
				cells[#cells + 1] = (r - 1) * w + c
				r, c = r + d[1], c + d[2]
			end
			if r <= h and c <= w and #cells > 0 then
				local j = B.at[(r - 1) * w + c]
				local e = #B.edges + 1
				B.edges[e] = { a = k, b = j, horiz = d[3], cells = cells,
					mr = (I.r + B.isl[j].r) / 2, mc = (I.c + B.isl[j].c) / 2 }
				B.of[k][#B.of[k] + 1] = e
				B.of[j][#B.of[j] + 1] = e
				B.val[e], B.mark[e], B.sol[e] = 0, false, 0
			end
		end
	end
	for e = 1, #B.edges do B.cross[e] = {} end
	local on = {}
	for e, E in ipairs(B.edges) do for _, c in ipairs(E.cells) do on[c] = on[c] or {}; on[c][#on[c] + 1] = e end end
	for _, list in pairs(on) do
		for x = 1, #list do for y = x + 1, #list do
			local e, f = list[x], list[y]
			if B.edges[e].horiz ~= B.edges[f].horiz then
				B.cross[e][#B.cross[e] + 1] = f
				B.cross[f][#B.cross[f] + 1] = e
			end
		end end
	end
	-- the answer, in the order the proof settled it
	for _, o in ipairs(p.order) do
		local e = Board.edgeBetween(B, B.at[o[1]], B.at[o[2]])
		if e then B.sol[e] = o[3]; B.order[#B.order + 1] = e end
	end
	return B
end

function Board.edgeBetween(B, a, b)
	if not a or not b then return nil end
	for _, e in ipairs(B.of[a]) do
		local E = B.edges[e]
		if (E.a == a and E.b == b) or (E.a == b and E.b == a) then return e end
	end
	return nil
end

function Board.sum(B, k)
	local s = 0
	for _, e in ipairs(B.of[k]) do s = s + B.val[e] end
	return s
end

function Board.full(B, k) return Board.sum(B, k) >= B.isl[k].n end

-- the bridges crossing span e that are down
function Board.crossers(B, e)
	local out = {}
	for _, f in ipairs(B.cross[e]) do if B.val[f] > 0 then out[#out + 1] = f end end
	return out
end

-- may another plank go across span e? ok, why ("max", "cross", "full", "mark"), blockers
function Board.canRaise(B, e)
	if B.val[e] >= 2 then return false, "max", {} end
	if B.mark[e] then return false, "mark", {} end
	local cr = Board.crossers(B, e)
	if #cr > 0 then return false, "cross", cr end
	local E = B.edges[e]
	local full = {}
	if Board.full(B, E.a) then full[#full + 1] = E.a end
	if Board.full(B, E.b) then full[#full + 1] = E.b end
	if #full > 0 then return false, "full", full end
	return true
end

function Board.set(B, e, v)
	B.val[e] = v
	if v > 0 then B.mark[e] = false end
end

function Board.raise(B, e)
	if not Board.canRaise(B, e) then return false end
	Board.set(B, e, B.val[e] + 1)
	return true
end

function Board.lower(B, e)
	if B.val[e] <= 0 then return false end
	Board.set(B, e, B.val[e] - 1)
	return true
end

-- a mark is the player's "no bridge here"; only on an empty span
function Board.toggleMark(B, e)
	if B.val[e] > 0 then return nil end
	B.mark[e] = not B.mark[e]
	return B.mark[e]
end

function Board.reset(B)
	for e = 1, #B.edges do B.val[e], B.mark[e] = 0, false end
end

function Board.planks(B)
	local s = 0
	for e = 1, #B.edges do s = s + B.val[e] end
	return s
end

-- bridges still owed over the whole chart
function Board.owed(B)
	local s = 0
	for k, I in ipairs(B.isl) do s = s + I.n end
	return s // 2 - Board.planks(B)
end

-- the networks: island -> group id, and the groups as lists
function Board.groups(B)
	local parent = {}
	for k = 1, #B.isl do parent[k] = k end
	local function find(x)
		while parent[x] ~= x do parent[x] = parent[parent[x]]; x = parent[x] end
		return x
	end
	for e, E in ipairs(B.edges) do
		if B.val[e] > 0 then parent[find(E.a)] = find(E.b) end
	end
	local g, list = {}, {}
	for k = 1, #B.isl do
		local root = find(k)
		g[k] = root
		list[root] = list[root] or {}
		local l = list[root]
		l[#l + 1] = k
	end
	return g, list
end

-- every island's state: "ok" (full), "open", "over"; and the sealed islands:
-- a group whose islands are all full while other islands lie outside it
-- can never join them, so the chain is broken
function Board.states(B)
	local S = { isl = {}, sealed = {}, badSet = {}, full = 0 }
	for k, I in ipairs(B.isl) do
		local s = Board.sum(B, k)
		if s == I.n then S.isl[k] = "ok"; S.full = S.full + 1
		elseif s > I.n then S.isl[k] = "over"; S.badSet["o" .. k] = true
		else S.isl[k] = "open" end
	end
	local _, list = Board.groups(B)
	local count = 0
	for _ in pairs(list) do count = count + 1 end
	if count > 1 then
		for _, l in pairs(list) do
			local shut = true
			for _, k in ipairs(l) do if S.isl[k] ~= "ok" then shut = false break end end
			if shut then
				for _, k in ipairs(l) do S.sealed[k] = true end
				S.badSet["s" .. l[1]] = true
			end
		end
	end
	return S
end

function Board.solved(B)
	for k, I in ipairs(B.isl) do if Board.sum(B, k) ~= I.n then return false end end
	local _, list = Board.groups(B)
	local count = 0
	for _ in pairs(list) do count = count + 1 end
	return count == 1
end

-- the next hint: a wrong bridge first (more planks than the answer), then
-- the proof's next span still short of the answer
function Board.hintEdge(B)
	for e = 1, #B.edges do
		if B.val[e] > B.sol[e] then return e end
	end
	for _, e in ipairs(B.order) do
		if B.val[e] < B.sol[e] then return e end
	end
	return nil
end

function Board.applyHint(B, e)
	if B.val[e] > B.sol[e] then Board.set(B, e, B.sol[e]); return "down" end
	-- the answer never crosses itself: any crosser down now is wrong, take it up
	for _, f in ipairs(Board.crossers(B, e)) do Board.set(B, f, 0) end
	Board.set(B, e, B.sol[e])
	return "up"
end

-- directions: 1 up, 2 down, 3 left, 4 right
Board.DIRS = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }
Board.OPP = { 2, 1, 4, 3 }

-- the span leaving island k in direction d, and the island across it
function Board.spanFrom(B, k, d)
	local I = B.isl[k]
	local dr, dc = Board.DIRS[d][1], Board.DIRS[d][2]
	for _, e in ipairs(B.of[k]) do
		local E = B.edges[e]
		local o = E.a == k and E.b or E.a
		local J = B.isl[o]
		local r, c = J.r - I.r, J.c - I.c
		if (dr ~= 0 and c == 0 and r * dr > 0) or (dc ~= 0 and r == 0 and c * dc > 0) then return e, o end
	end
	return nil
end

-- with no span that way: the nearest island that way, straight ahead first
function Board.jump(B, k, d)
	local I = B.isl[k]
	local dr, dc = Board.DIRS[d][1], Board.DIRS[d][2]
	local best, score = nil, 1e9
	for j, J in ipairs(B.isl) do
		local r, c = J.r - I.r, J.c - I.c
		local ahead = r * dr + c * dc
		local side = math.abs(r * dc + c * dr)
		if ahead > 0 then
			local s = ahead + side * 2
			if s < score then best, score = j, s end
		end
	end
	return best
end

-- the direction island k sees span e in
function Board.dirOf(B, k, e)
	for d = 1, 4 do if Board.spanFrom(B, k, d) == e then return d end end
	return nil
end

-- some span of island k: facing d if it has one, else the first it has
function Board.face(B, k, d)
	if d and Board.spanFrom(B, k, d) then return d end
	for dd = 1, 4 do if Board.spanFrom(B, k, dd) then return dd end end
	return nil
end

-- the span the cursor starts on: nearest the middle of the chart
function Board.centreEdge(B)
	local best, score = 1, 1e9
	for e, E in ipairs(B.edges) do
		local s = math.abs(E.mr - (B.h + 1) / 2) + math.abs(E.mc - (B.w + 1) / 2)
		if s < score then best, score = e, s end
	end
	return best
end
