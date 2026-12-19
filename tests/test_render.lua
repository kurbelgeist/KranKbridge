-- test_render.lua: main.lua's real update loop and every draw path, with the
-- playdate global stubbed and import mapped to dofile. pdc does not resolve
-- globals, so a typo here would only explode on device.  lua tests/test_render.lua
local passes, fails = 0, 0
local function ok(c, m) if c then passes = passes + 1 else fails = fails + 1; print("FAIL: " .. m) end end

local held, crank, ms, docked = {}, 0, 0, false
local prevHeld, taps = {}, {}
local calls, offscreen, texts, maxTextH = {}, 0, 0, 0
local saved = nil
local function rec(name)
	return function(...)
		calls[name] = (calls[name] or 0) + 1
		local a = { ... }
		if name == "fillRect" or name == "drawRect" then
			local x, y, w, h = a[1], a[2], a[3], a[4]
			for i = 1, 4 do if type(a[i]) ~= "number" then error(name .. " arg " .. i .. " is " .. tostring(a[i])) end end
			if x + w < 0 or x > 400 or y + h < 0 or y > 240 then
				offscreen = offscreen + 1
				if offscreen == 1 then print("offscreen:", name, x, y, w, h, debug.traceback()) end
			end
		elseif name == "fillPolygon" or name == "drawPolygon" or name == "drawLine" or name == "fillTriangle" or name == "fillCircleAtPoint" or name == "drawCircleAtPoint" or name == "fillRoundRect" or name == "drawRoundRect" then
			for i = 1, #a do if type(a[i]) ~= "number" then error(name .. " arg " .. i .. " is " .. tostring(a[i])) end end
		elseif name == "setPattern" then
			assert(type(a[1]) == "table" and (#a[1] == 8 or #a[1] == 16), "setPattern wants 8 or 16 rows")
		end
	end
end
local img = setmetatable({ getSize = function() return 100, 26 end }, { __index = function(_, k) return rec("img." .. k) end })
local fontH = {}
local function newFont(path)
	local f = io.open("source/" .. path .. ".fnt", "r")
	assert(f, "font missing: " .. path); f:close()
	local h = path:find("24") and 26 or path:find("20") and 22 or path:find("11") and 14 or 13
	return {
		getTextWidth = function(_, s) assert(type(s) == "string", "getTextWidth needs a string") return #s * math.floor(h * 0.6) end,
		getHeight = function() return h end,
		drawText = function(_, s, x, y)
			assert(type(s) == "string", "drawText needs a string")
			assert(type(x) == "number" and type(y) == "number", "drawText needs numbers")
			if not s:match("^%d$") then texts = texts + 1 end -- an island's number is board, not HUD
			maxTextH = math.max(maxTextH, h)
		end,
	}
end
local gfx = setmetatable({
	kColorBlack = 0, kColorWhite = 1, kColorClear = 2, kDrawModeFillWhite = 3, kDrawModeCopy = 4, kDrawModeFillBlack = 5,
	image = { new = function() return img end, kDitherTypeBayer2x2 = 1 },
	font = { new = newFont },
}, { __index = function(_, k) return rec(k) end })

local function soundObj() return setmetatable({}, { __index = function() return function() end end }) end
local menu, menuItems = {}, 0
playdate = {
	graphics = gfx,
	sound = { kWaveSquare = 1, kWaveTriangle = 2, kWaveNoise = 3, kWaveSine = 4,
		synth = { new = soundObj }, instrument = { new = soundObj }, track = { new = soundObj },
		sequence = { new = soundObj }, getCurrentTime = function() return ms / 1000 end },
	display = { setRefreshRate = function() end, setOffset = function() end },
	datastore = { read = function() return saved end, write = function(t) saved = t end },
	getSystemMenu = function()
		return {
			addOptionsMenuItem = function(_, title, _, _, cb) menu[title] = cb; menuItems = menuItems + 1; return title end,
			addCheckmarkMenuItem = function(_, title, _, cb) menu[title] = cb; menuItems = menuItems + 1; return title end,
			addMenuItem = function(_, title, cb) menu[title] = cb; menuItems = menuItems + 1; return title end,
			removeMenuItem = function(_, it) menu[it] = nil; menuItems = menuItems - 1 end,
		}
	end,
	getTime = function() return { year = 2026, month = 12, day = 12, weekday = 6, hour = 10, minute = 0, second = 0, millisecond = 0 } end,
	kButtonUp = "up", kButtonDown = "down", kButtonLeft = "left", kButtonRight = "right", kButtonA = "a", kButtonB = "b",
	buttonIsPressed = function(b) return held[b] == true end,
	buttonJustPressed = function(b) return taps[b] == true or (held[b] == true and not prevHeld[b]) end,
	getCrankPosition = function() return crank end,
	isCrankDocked = function() return docked end,
	getCurrentTimeMilliseconds = function() return ms end,
}
function import(name)
	if not name:find("CoreLibs") then dofile("source/" .. name .. ".lua") end
end
dofile("source/main.lua")

local function frames(n, step)
	for _ = 1, n do
		crank = (crank + (step or 0)) % 360
		ms = ms + 33
		playdate.update()
		for k in pairs(prevHeld) do prevHeld[k] = nil end
		for k, v in pairs(held) do prevHeld[k] = v end
		taps = {}
	end
end
local function textsIn(n)
	local before = texts
	frames(1)
	return texts - before
end

frames(60)
ok(game.state == "title", "boots to the attract title through pd.update")
ok(Music.current() == "title", "the title has its loop")
ok(game.day == 20799, "the daily day number comes from the real clock (2026-12-12)")
ok(textsIn(1) <= 3, "title text budget <= 3")
for _ = 1, 30 * 30 do frames(1) end -- whole demo charts, bridge by bridge
taps.a = true; frames(1)
ok(game.state == "select", "a tap shorter than one frame reaches the select screen")
ok(textsIn(1) <= 8, "select text budget <= 8")
ok(menu.music and menu.crank, "the select screen offers crank and music")

for t = 1, 7 do game.tab = t; game.focus = "tabs"; frames(3) end
game.tab = 7; game.focus = "lots"
for f = 1, #Const.FEATS do game.featCursor = f; frames(1) end
ok(textsIn(1) <= 8, "feats text budget <= 8")
for d = 1, 5 do
	game.tab = d + 1; game.focus = "lots"
	for i = 1, #Districts[d].maps, 5 do game.lots[d] = i; frames(1) end
	game.lots[d] = 1
	ok(textsIn(1) <= 8, "select text budget <= 8 on " .. Districts[d].name)
end
game.tab = 2; game.focus = "lots"; game.lots[1] = 1
taps.a = true; frames(1)
ok(game.state == "play", "A on Shallows 1 starts a chart")
ok(menu.hint and menu.restart and menu.leave and not menu.music and not menu.crank, "the play menu offers hint, restart and leave (3 items max)")
ok(game.play.coach == 1, "Shallows 1 opens with the coach")
frames(10)
game.play.coach = nil
local tN = textsIn(1); ok(tN <= 4, "gameplay text budget <= 4 (" .. tN .. ")")
frames(12, 15)
ok(Board.planks(game.play.B) >= 1, "cranking in play winds a plank across")
-- half a turn shows the plank growing across
frames(2, 15)
taps.b = true; frames(3)
taps.a = true; frames(3)
-- an overfull island and a sealed group draw and are named
do
	local Pp = game.play
	local Bd = Pp.B
	Board.reset(Bd)
	for e = 1, #Bd.edges do Bd.val[e] = 2 end
	Pp.S = Board.states(Bd); Pp.settle = 9
	ok(Ui.problem(Bd, Pp.S) ~= nil, "a wrong island is named in words (" .. tostring(Ui.problem(Bd, Pp.S)) .. ")")
	frames(8)
	Board.reset(Bd); Pp.S = Board.states(Bd)
end

-- every sea draws, cursor walked around, a hint from the menu, then the ceremony through every beat
for d = 1, 5 do
	Game.start(game, {}, d, 1)
	game.play.coach = nil
	frames(20, 12)
	for _, k in ipairs({ "down", "right", "up", "left", "down", "down", "right" }) do taps[k] = true; frames(3) end
	frames(10, 13)
	frames(10, -9)
end
menu.hint(); frames(2)
ok(game.play.hints == 1, "the menu hint reaches the game through readInput")
local guard = 0
while game.state == "play" and guard < 400 do menu.hint(); frames(1); guard = guard + 1 end
ok(game.state == "solved", "hints finish the chart")
ok(Music.current() == "solved", "the ceremony has its loop")
for _ = 1, 30 * 12 do frames(1) end
local rN = textsIn(1); ok(rN <= 7, "results text budget <= 7 (" .. rN .. ")")
taps.a = true; frames(2)
ok(saved and saved.solved, "the record is written to the datastore")

-- resume resyncs the crank: no teleport
crank = 100
playdate.gameWillResume()
frames(1)
ok(not game.play or math.abs(game.play.acc) < 1, "resuming does not bank the menu's crank travel")

-- restart asks first; leave keeps the chart in the save and resumes it
Game.start(game, {}, 2, 3)
game.play.coach = nil
frames(8, 50)
local placed = Board.planks(game.play.B)
ok(placed > 0, "planks went down on Reef 3")
menu.restart(); frames(3)
ok(game.play.confirm and Board.planks(game.play.B) == placed, "restart from the menu asks before clearing")
taps.b = true; frames(2)
ok(not game.play.confirm and Board.planks(game.play.B) == placed, "B keeps the chart")
menu.leave(); frames(2)
ok(game.state == "select" and saved.wip and saved.wip["2:3"], "leave returns to the lots and saves the chart in progress")
ok(menuItems <= 3, "never more than three system menu items (" .. menuItems .. ")")
playdate.gameWillPause()
Game.start(game, {}, 2, 3)
ok(Board.planks(game.play.B) == placed and game.play.resumed, "reopening the lot resumes the chart")
-- the daily tab starts the daily chart
game.state = "select"; game.tab = 1; game.focus = "tabs"
taps.a = true; frames(2)
ok(game.state == "play" and game.play.d == "daily", "A on the daily tab sails out")
menu.leave(); frames(2)
-- a mangled save loads safely
saved = { preset = "Z", daily = { streak = "x" }, solved = { ["1:1"] = { t = 5 }, ["1:2"] = 7, [3] = { t = 1, s = 1 } }, wip = { ["2:3"] = { spans = "0x1" }, ["2:4"] = { spans = "0120" }, [4] = {} }, planks = "lots" }
local s2 = Store.load()
ok(s2.preset == Const.PRESET_DEFAULT and s2.daily.best == 0 and next(s2.solved) == nil and s2.wip["2:3"] == nil and s2.wip["2:4"].spans == "0120" and s2.wip[4] == nil and s2.planks == 0, "Store.load cleans a mangled save")
saved = nil



-- randomized input through the real loop
math.randomseed(11)
local keys = { "up", "down", "left", "right", "a", "b" }
local err
for f = 1, 6000 do
	for _, k in ipairs(keys) do
		if math.random() < 0.05 then held[k] = not held[k] end
		if math.random() < 0.03 then taps[k] = true end
	end
	if math.random() < 0.002 and menu.hint then menu.hint() end
	if math.random() < 0.0005 and menu.restart then menu.restart() end
	local good, e = pcall(frames, 1, (math.random() - 0.5) * 60)
	if not good then err = e; break end
end
ok(not err, "6000 frames of random input through pd.update: " .. tostring(err))
ok(offscreen == 0, "no primitive drawn wholly off-screen (" .. offscreen .. ")")
ok(maxTextH >= 13, "HUD text is at least 13 px tall")

print(passes .. " passed, " .. fails .. " failed")
os.exit(fails == 0 and 0 or 1)
