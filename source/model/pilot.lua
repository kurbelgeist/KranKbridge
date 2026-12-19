-- model/pilot.lua: a bot that plays a chart through the real input path.
-- Plain Lua. It walks the cursor island to island toward the proof's next
-- span, aims at it and winds planks across, a detent at a time, like a
-- person. Used by the probe (every shipped map solvable through Game.tick)
-- and by the poser builds.

Pilot = {}

function Pilot.new(speed, pause, think)
	return { speed = speed or 30, pause = pause or 0.1, think = think or 0, wait = 0, frames = 0 }
end

local NAMES <const> = { "upP", "downP", "leftP", "rightP" }

-- the first step (a direction) from island s toward island a or b, over spans
local function route(B, s, goal)
	local prev, q, head = { [s] = 0 }, { s }, 1
	while head <= #q do
		local k = q[head]; head = head + 1
		if goal[k] then
			local cur = k
			while prev[cur] ~= 0 do
				local pk, d = prev[cur][1], prev[cur][2]
				if pk == s then return d end
				cur = pk
			end
			return nil
		end
		for d = 1, 4 do
			local _, o = Board.spanFrom(B, k, d)
			if o and prev[o] == nil then prev[o] = { k, d }; q[#q + 1] = o end
		end
	end
	return nil
end

function Pilot.input(P, G, dt)
	local inp = { crank = 0 }
	P.frames = P.frames + 1
	if G.state ~= "play" then return inp end
	local S = G.play
	local B = S.B
	local want = Board.hintEdge(B)
	if not want then return inp end
	P.wait = P.wait - dt
	if want ~= P.want then P.want = want; P.wait = math.max(P.wait, P.think) end
	if B.val[want] > B.sol[want] then inp.hint = true; return inp end
	if S.e ~= want then
		if P.wait > 0 then return inp end
		P.wait = P.pause
		local W = B.edges[want]
		local d
		if S.k == W.a or S.k == W.b then d = Board.dirOf(B, S.k, want)
		else d = route(B, S.k, { [W.a] = true, [W.b] = true }) end
		if d then inp[NAMES[d]] = true else inp.hint = true end
		return inp
	end
	if not Board.canRaise(B, want) then inp.hint = true; return inp end
	inp.crank = P.speed
	return inp
end
