-- constants.lua: every tuning number. Plain Lua.
Const = {
	FPS = 30,
	BPM = 96,

	-- crank degrees per plank wound across; system menu "crank" picks one (SKILL §0)
	PRESETS = { A = 90, B = 120, C = 180 },
	PRESET_DEFAULT = "A",
	SELECT_STEP = 36,      -- degrees per lot on the select screen

	-- d-pad auto-repeat
	REPEAT_DELAY = 0.28,
	REPEAT_EVERY = 0.11,

	-- the chart sits left of the panel; cell px by map width
	CELL = { [7] = 32, [9] = 29, [11] = 27, [12] = 25, [14] = 21 },
	PANEL_X = 306,         -- the panel starts here

	-- solved ceremony beats (seconds from solve)
	BEAT_PLANK = 0.12,     -- per bridge ringing, in proof order
	BEAT_FLAGS = 0.7,      -- the islands raise their flags
	BEAT_STAMP = 0.9,      -- then the name, time and flags
	CEREMONY_MIN = 1.2,    -- A before this only skips ahead

	-- one tier table: shake and note count move together (SKILL §8)
	TIERS = {
		{ shake = 0, notes = 1 }, -- a plank
		{ shake = 1, notes = 2 }, -- an island is full
		{ shake = 3, notes = 5 }, -- the whole chain
	},

	UNLOCK_AHEAD = 3,      -- maps open past the number solved in a sea
}

-- feats; id, title, how. Mapped to Playdate Achievements ids of the same name.
Const.FEATS = {
	{ id = "first_span", name = "First Span", how = "Join any chain" },
	{ id = "shallows", name = "Wading Out", how = "Every Shallows map" },
	{ id = "reef", name = "Reef Walker", how = "Every Reef map" },
	{ id = "lagoon", name = "Lagoon Keeper", how = "Every Lagoon map" },
	{ id = "straits", name = "Strait Talker", how = "Every Straits map" },
	{ id = "storm", name = "Storm Wright", how = "Every Storm Isles map" },
	{ id = "first_storm", name = "Into the Storm", how = "Join a Storm Isles map" },
	{ id = "no_hint_storm", name = "Steady Rope", how = "Storm Isles, no hint" },
	{ id = "fast_lagoon", name = "Quick Knots", how = "A Lagoon map in 2:00" },
	{ id = "flags_10", name = "Ten Flags", how = "3 flags on 10 maps" },
	{ id = "daily", name = "Morning Tide", how = "Join a daily map" },
	{ id = "streak_7", name = "Full Week", how = "Dailies 7 days running" },
	{ id = "planks", name = "Bridgewright", how = "Wind 1000 planks" },
	{ id = "maps_100", name = "Archipelago", how = "100 maps joined" },
}
