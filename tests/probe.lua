-- probe.lua: every shipped map solved through the real Game.tick by the
-- pilot, with no hints, inside its par (SKILL §5 puzzle probe).
dofile("tests/load.lua")
local fails, total, worst = 0, 0, 0
local function run(d, i, p)
	local G = Game.new({ save = {} })
	local evs = {}
	G.state = "select"
	if d == "daily" then G.day = 0; Daily[Game.dailyIndex(0)] = p end
	Game.start(G, evs, d, i)
	G.play.coach = nil
	local bot = Pilot.new(30, 0.12, 0)
	local t = 0
	while G.state == "play" and t < 3600 do
		local inp = Pilot.input(bot, G, 1 / 30)
		Game.tick(G, inp, 1 / 30)
		t = t + 1 / 30
	end
	total = total + 1
	local ok = G.state == "solved" and G.play.hints == 0
	if not ok then
		fails = fails + 1
		if fails < 6 then print("FAIL", d, i, G.state, G.play.hints) end
	end
	local ratio = t / p.par
	if ratio > worst then worst = ratio end
	return ok, t
end
local mx = 0
for d, D in ipairs(Districts) do
	for i, p in ipairs(D.maps) do local _, t = run(d, i, p); if t > mx then mx = t end end
end
local keep = Daily[Game.dailyIndex(0)]
for i, p in ipairs(Daily) do run("daily", 0, p) end
Daily[Game.dailyIndex(0)] = keep
print(string.format("%d maps, %d failed, slowest bot %.0f s, worst bot/par %.2f", total, fails, mx, worst))
os.exit(fails == 0 and 0 or 1)
