-- music.lua: one loop per state (SKILL §8), all in D dorian at Const.BPM, a
-- slow sea shanty in 6/8 on playdate.sound.sequence. Patterns are plain
-- tables of {step, midi, length} in 16ths (12 steps a bar), built below from
-- chord lists. The play loop is quiet, sparse and long, so a person can think
-- over it for twenty minutes.

local snd <const> = playdate.sound

Music = {}

local STEPS_PER_S <const> = Const.BPM / 60 * 4
local BAR <const> = 12
-- chords: bass note and two pad notes
local CH <const> = {
	Dm = { 38, 57, 62 }, C = { 36, 55, 64 }, G = { 43, 59, 62 }, Am = { 45, 57, 64 }, F = { 41, 57, 60 },
}

-- 6/8 swell: bass on one, the pad chord on the two dotted beats
local function waltz(chords, padLen)
	local bass, pad = {}, {}
	for k, name in ipairs(chords) do
		local c, s = CH[name], (k - 1) * BAR + 1
		bass[#bass + 1] = { s, c[1], 3 }
		if padLen then
			pad[#pad + 1] = { s, c[2], padLen }; pad[#pad + 1] = { s, c[3], padLen }
		else
			for _, b in ipairs({ 4, 10 }) do
				pad[#pad + 1] = { s + b - 1, c[2], 3 }; pad[#pad + 1] = { s + b - 1, c[3], 3 }
			end
		end
	end
	return bass, pad
end

local function pattern(chords, lead, padLen, hat)
	local bass, pad = waltz(chords, padLen)
	return { len = #chords * BAR, bass = bass, pad = pad, lead = lead, hat = hat or {} }
end

local PATTERNS = {
	-- the title: a shanty tune over the swell, planks going down one by one
	title = pattern({ "Dm", "C", "Dm", "Am", "Dm", "C", "F", "Dm" }, {
		{ 1, 69, 6 }, { 7, 72, 3 }, { 10, 74, 3 }, { 13, 76, 6 }, { 19, 74, 6 },
		{ 25, 69, 6 }, { 31, 67, 3 }, { 34, 65, 3 }, { 37, 64, 12 },
		{ 49, 69, 6 }, { 55, 72, 3 }, { 58, 74, 3 }, { 61, 77, 6 }, { 67, 76, 6 },
		{ 73, 74, 6 }, { 79, 72, 3 }, { 82, 69, 3 }, { 85, 74, 12 },
	}, nil, { 1, 25, 49, 73 }),
	-- play: long and sparse, held chords, a phrase every few bars
	play = pattern({ "Dm", "Dm", "C", "C", "Dm", "Dm", "Am", "Am", "F", "F", "C", "G", "Dm", "C", "Dm", "Dm" }, {
		{ 13, 74, 6 }, { 19, 72, 6 }, { 25, 69, 12 },
		{ 61, 65, 6 }, { 67, 67, 6 }, { 73, 69, 12 },
		{ 109, 72, 6 }, { 115, 74, 6 }, { 121, 76, 12 },
		{ 157, 74, 6 }, { 163, 72, 3 }, { 166, 69, 3 }, { 169, 62, 12 },
	}, 10, { 1, 49, 97, 145 }),
	-- the ceremony: a short bright turn that loops softly under the stamp
	solved = pattern({ "Dm", "F", "C", "Dm" }, {
		{ 1, 69, 3 }, { 4, 74, 3 }, { 7, 77, 6 }, { 13, 76, 3 }, { 16, 74, 3 }, { 19, 72, 6 },
		{ 25, 76, 3 }, { 28, 79, 3 }, { 31, 81, 6 }, { 37, 86, 10 },
	}, nil, { 1, 13, 25, 37 }),
}

local seqs, current = {}, nil
Music.enabled = true

local function instrument(wave, a, d, s, r, vol, voices)
	local inst = snd.instrument.new()
	for _ = 1, voices or 1 do
		local syn = snd.synth.new(wave)
		syn:setADSR(a, d, s, r)
		syn:setVolume(vol)
		inst:addVoice(syn)
	end
	return inst
end

local function track(inst, notes, drum)
	local t = snd.track.new()
	t:setInstrument(inst)
	for _, n in ipairs(notes) do
		if drum then t:addNote(n, drum, 1, 1) else t:addNote(n[1], n[2], n[3], 1) end
	end
	return t
end

function Music.init()
	local bassI = instrument(snd.kWaveTriangle, 0.01, 0.3, 0.3, 0.25, 0.42)
	local leadI = instrument(snd.kWaveSine, 0.005, 0.35, 0.2, 0.35, 0.3)
	local hatI = instrument(snd.kWaveNoise, 0.001, 0.02, 0, 0.01, 0.05)
	for name, p in pairs(PATTERNS) do
		local s = snd.sequence.new()
		local padI = instrument(snd.kWaveSine, 0.05, 0.4, 0.4, 0.5, 0.12, 2) -- two voices: chords
		s:addTrack(track(bassI, p.bass))
		s:addTrack(track(padI, p.pad))
		s:addTrack(track(leadI, p.lead))
		s:addTrack(track(hatI, p.hat, 90))
		s:setTempo(STEPS_PER_S)
		s:setLoops(1, p.len, 0)
		seqs[name] = s
	end
end

function Music.play(name)
	if name == current or not seqs[name] then return end
	if current then seqs[current]:stop() end
	current = name
	if Music.enabled then seqs[name]:play() end
end

function Music.setEnabled(on)
	Music.enabled = on
	if current then
		if on then seqs[current]:play() else seqs[current]:stop() end
	end
end

function Music.current() return current end
Music.PATTERNS = PATTERNS
