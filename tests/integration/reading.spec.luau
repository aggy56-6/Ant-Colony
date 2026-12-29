-- Nothing on any screen may be too close in colour to what is behind it (tests/support/contrast), and
-- every sentence, name and number of the game can be read on the smallest phone: nothing cut off, nothing hidden, no
-- letters below nine pixels. It goes through the real screens with everything at its longest (the "all_" shots of
-- tools/preview/ui/content), so new texts are judged without being listed here. `lune run tools/readable` says the same
-- for more screens and sizes; tests/support/legible has the rules.
local readings = require("../support/readings")
local shots = require("../../tools/preview/ui/shots")

local PHONE = { 667, 375, true }
local OFTEN = { -- shown to everybody, or full of their own words
	"hud$",
	"^hud_protected",
	"^colony_",
	"^queens",
	"^daily",
	"^gifts",
	"^hud_gift",
	"^trial_",
	"^supercolony",
	"^premium",
	"^prestige",
	"^settings",
	"^popup",
	"^offline_rich",
	"^sell$",
	"^quests",
	"^tip_",
	"^tutorial_",
	"^shop_codes",
}

local UPRIGHT = { 375, 667, true } -- a phone held upright: 640 virtual pixels wide, and the shortest there is
local WINDOWS = { -- what fills all of it, with everything at its longest
	"^shop$",
	"^shop_codes",
	"^live_shop_passes",
	"^sell",
	"^all_craft",
	"^all_quests",
	"^all_index",
	"^all_settings",
	"^all_premium",
	"^all_research",
	"^all_queens",
	"^all_armies",
	"^all_land",
	"^all_spells",
	"^all_allies",
	"^supercolony$",
	"^supercolony_[fmpqw]",
	"^prestige$",
	"^prestige_[lm]",
	"^prestige_roadmap",
	"^daily",
	"^gifts$",
	"^gifts_ready",
	"^games_menu",
	"^trial_play",
	"^trial_wave",
	"^trial_cards",
	"^trial_pause",
}

local MAIN = { -- the main screen upright, alone and under tips, lessons and dialogs
	"hud$",
	"^hud_protected",
	"^hud_gift",
	"^trial_door",
	"^tip_",
	"^tutorial_",
}

local LARGE = { 1920, 1080, false } -- a computer: letters may not shrink below 14 pixels there

local judged = {} -- every pattern below
local function check(patterns, size)
	size = size or PHONE
	if size ~= UPRIGHT then -- `rest` still looks at the usual layout of those
		for _, pattern in patterns do
			table.insert(judged, pattern)
		end
	end
	return function(t)
		local wrong, n = {}, 0
		for _, shot in shots.list do
			local name = shot[1]
			local wanted = false
			for _, pattern in patterns do
				wanted = wanted or name:find(pattern) ~= nil
			end
			if not wanted or name:find("film") then
				continue
			end
			n += 1
			for _, f in readings(shot, size) do
				table.insert(wrong, `{f.kind} ({f.much}): "{f.text}" at {f.path} on the screen "{name}"`)
			end
		end
		t.ok(n > 0, "no such shot")
		if #wrong > 0 then
			error(
				`{#wrong} texts cannot be read at {size[1]}x{size[2]}:\n  {table.concat(
					wrong,
					"\n  ",
					1,
					math.min(25, #wrong)
				)}`,
				0
			)
		end
	end
end

-- What the others leave out: dialogs, results, boards and signs. Only colours are judged there, and whether a finger can press.
local function rest(t)
	local wrong = {}
	for _, shot in shots.list do
		local seen = shot[1]:find("film") ~= nil
		for _, pattern in judged do
			seen = seen or shot[1]:find(pattern) ~= nil
		end
		for _, f in if seen then {} else readings(shot, PHONE) do
			if f.kind == "faint" or f.kind == "deaf" then
				table.insert(wrong, `"{f.text}" ({f.much}) at {f.path} on the screen "{shot[1]}"`)
			end
		end
	end
	t.eq(
		table.concat(wrong, "\n  "),
		"",
		"too close in colour to what is behind it, or a button with something Active in it"
	)
end

return {
	["no words or marks fade into what is behind them on any other screen"] = rest,
	["the tutorial, tips, goals, events and notices"] = check({
		"^all_steps",
		"^all_tips",
		"^all_goals",
		"^all_events",
		"^all_toasts",
		"^all_questions",
		"^all_packs",
		"^all_bars",
		"^all_notes",
		"^all_offline",
	}),
	["every building, in its card, the Index, the shop and the stash"] = check({
		"^all_buildings",
		"^all_sites",
		"^all_index",
		"^all_shop",
		"^shop_robux",
		"^all_night",
		"^all_stash",
		"^all_sell",
		"^all_craft",
	}),
	["every instinct, queen and territory"] = check({
		"^all_research",
		"^all_queens",
		"^all_reveals",
		"^all_terr",
		"^all_travel",
	}),
	["quests, challenges, colonies and the interface, with the longest names and largest numbers"] = check({
		"^all_quests",
		"^all_hourly",
		"^all_challenges",
		"^all_hud",
		"^all_ranking",
		"^all_boss",
		"^all_armies",
		"^all_land",
		"^all_digs",
		"^all_spells",
		"^all_allies",
		"^all_settings",
		"^all_premium",
	}),
	["cards, boards and names on a computer"] = check({
		"^all_shop",
		"^shop_robux",
		"^all_index",
		"^all_stash",
		"^all_ranking",
		"^all_hourly",
		"^well_card",
		"^gift_notice",
	}, LARGE),
	["the windows on a phone held upright"] = check(WINDOWS, UPRIGHT),
	["the main screen, tips and lessons on a phone held upright"] = check(MAIN, UPRIGHT),
	["the screens as they are most of the time"] = check(OFTEN),
}
