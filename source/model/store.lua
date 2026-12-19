-- model/store.lua: the one persistence module (datastore). Records per map,
-- the daily streak, feats, planks wound, the maps in progress, the crank
-- preset and the music switch. Everything read back is checked: a partial or
-- old save must never reach the game as a nil it will index. Keys are strings
-- (integer-keyed tables come back from the datastore with string keys).
Store = {}

local function num(x, d) return tonumber(x) or d end

function Store.load()
	local d = playdate.datastore.read("krankbridge")
	if type(d) ~= "table" then d = {} end
	local solved = {}
	if type(d.solved) == "table" then
		for k, r in pairs(d.solved) do
			if type(k) == "string" and type(r) == "table" and tonumber(r.t) and tonumber(r.s) then
				solved[k] = { t = tonumber(r.t), s = tonumber(r.s) }
			end
		end
	end
	local dl = type(d.daily) == "table" and d.daily or {}
	local feats = {}
	if type(d.feats) == "table" then for k, v in pairs(d.feats) do if type(k) == "string" and v == true then feats[k] = true end end end
	local wip = {}
	if type(d.wip) == "table" then
		for k, c in pairs(d.wip) do
			if type(k) == "string" and type(c) == "table" and type(c.spans) == "string" and c.spans:match("^[0-3]*$") then
				wip[k] = { spans = c.spans, time = num(c.time, 0), hints = num(c.hints, 0), seq = num(c.seq, 0) }
			end
		end
	end
	return {
		solved = solved, feats = feats, planks = num(d.planks, 0), wip = wip, wipSeq = num(d.wipSeq, 0),
		daily = { last = num(dl.last, -1), streak = num(dl.streak, 0), best = num(dl.best, 0) },
		preset = Const.PRESETS[d.preset] and d.preset or Const.PRESET_DEFAULT,
		music = d.music ~= false,
	}
end

function Store.save(s)
	playdate.datastore.write({
		solved = s.solved, daily = s.daily, feats = s.feats, planks = s.planks, wip = s.wip, wipSeq = s.wipSeq,
		preset = s.preset, music = s.music,
	}, "krankbridge")
end
