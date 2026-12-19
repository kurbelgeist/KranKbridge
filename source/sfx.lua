-- sfx.lua: every cue, in D dorian (the music's key), played at once (Kai's
-- CrankOrbit verdict: the player's own sounds never wait for the beat). A
-- plank's pitch climbs with the planks already on its island pair; a long span
-- sounds lower than a short one, like a longer rope.

local snd <const> = playdate.sound

Sfx = {}

local v = {}
local function voice(name, wave, a, d, s, r, vol)
	local syn = snd.synth.new(wave)
	syn:setADSR(a, d, s, r)
	syn:setVolume(vol)
	v[name] = syn
end

-- D dorian from D4
local LADDER <const> = { 62, 64, 65, 67, 69, 71, 72, 74, 76, 77, 79, 81 }
Sfx.LADDER = LADDER

function Sfx.init()
	voice("plank", snd.kWaveTriangle, 0, 0.12, 0.05, 0.12, 0.5)
	voice("knock", snd.kWaveNoise, 0, 0.03, 0, 0.02, 0.25)
	voice("down", snd.kWaveTriangle, 0, 0.06, 0, 0.05, 0.35)
	voice("tick", snd.kWaveSquare, 0, 0.015, 0, 0.01, 0.12)
	voice("buzz", snd.kWaveSquare, 0, 0.07, 0, 0.03, 0.22)
	voice("chime", snd.kWaveSine, 0, 0.3, 0.2, 0.3, 0.5)
	voice("bell", snd.kWaveTriangle, 0, 0.5, 0.1, 0.4, 0.5)
	voice("ring", snd.kWaveSine, 0, 0.2, 0.1, 0.25, 0.45)
	voice("thud", snd.kWaveNoise, 0, 0.12, 0, 0.05, 0.35)
	voice("pad", snd.kWaveSine, 0.2, 0.6, 0.3, 0.8, 0.3)
end

local function seq(name, notes, gap, len, vel)
	local now = snd.getCurrentTime()
	for i, n in ipairs(notes) do v[name]:playMIDINote(n, vel or 0.8, len or gap, now + (i - 1) * gap) end
end

local function rung(k) return LADDER[math.max(1, math.min(#LADDER, k))] end

function Sfx.play(e, G)
	local k = e.kind
	if k == "plank" then
		if e.dir < 0 then
			v.down:playMIDINote(e.v == 0 and 57 or 60, 0.6, 0.07)
		else
			-- shorter span, higher note; the second plank a fifth above the first
			local base = rung(9 - math.min(6, e.len or 1)) + (e.v == 2 and 7 or 0)
			v.plank:playMIDINote(base, 0.8, 0.12)
			v.knock:playMIDINote(60, 0.5, 0.02, snd.getCurrentTime() + 0.05)
		end
	elseif k == "refuse" then seq("buzz", { 43, 42 }, 0.05, 0.04)
	elseif k == "move" then v.tick:playMIDINote(86, 0.5, 0.015)
	elseif k == "aim" then v.tick:playMIDINote(81, 0.4, 0.015)
	elseif k == "edge" then v.thud:playMIDINote(40, 0.5, 0.04)
	elseif k == "mark" then v.tick:playMIDINote(e.on and 74 or 69, 0.6, 0.02)
	elseif k == "island_ok" then seq("chime", { 69, 74 }, 0.07, 0.12)
	elseif k == "unit_bad" then seq("buzz", { 47, 46 }, 0.09, 0.08)
	elseif k == "hint" then seq("chime", { 74, 77, 81 }, 0.05, 0.08, 0.5)
	elseif k == "restart" then seq("down", { 74, 69, 62 }, 0.06)
	elseif k == "solved" then seq("bell", { 62, 69, 74, 77 }, 0.08, 0.2)
	elseif k == "ring" then
		-- the chain plays itself back, bridge by bridge, up the ladder
		v.ring:playMIDINote(rung((e.k - 1) % #LADDER + 1), 0.6, 0.12)
	elseif k == "flags" then seq("pad", { 50, 57, 62, 65 }, 0.02, 1.2, 0.5)
	elseif k == "stamp" then
		v.thud:playMIDINote(36, 1, 0.12)
		local notes = { 74, 77, 81 }
		local out = {}
		for s = 1, e.flags do out[s] = notes[s] end
		seq("bell", out, 0.18, 0.25)
	elseif k == "feat" then seq("chime", { 69, 74, 77, 81 }, 0.09, 0.2)
	elseif k == "tab" or k == "lot" or k == "focus" then v.tick:playMIDINote(k == "tab" and 79 or 86, 0.5, 0.02)
	elseif k == "locked" then seq("buzz", { 43, 42 }, 0.05, 0.04)
	elseif k == "start" then seq("plank", { 62, 65, 69 }, 0.07, 0.1, 0.6)
	elseif k == "ask" then seq("tick", { 86, 81 }, 0.05)
	end
end
