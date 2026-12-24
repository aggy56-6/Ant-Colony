-- lune run tools/war [seeds] [stage filter] [kind filter]
-- Real sieges on the real server: colonies at several stages send their whole army against every kind of wild land, and
-- keep hatching while they fight. Prints how often the flag went up, how long that took, the fewest soldiers left at any
-- moment (share of the army) and how many died. Read it after changing Config/Territories, Units or Barracks.
local process = require("@lune/process")
local Harness = require("../tests/harness")

local SEEDS = tonumber(process.args[1]) or 2
local STAGES = process.args[2] or ""
local KINDS = process.args[3] or ""
local PATIENCE = 600 -- seconds after which an attack counts as failed

local MID = { "bite_1", "bite_2", "shell_1", "shell_2", "swarm_1", "legs_1" }
local LATE = { "bite_3", "shell_3", "swarm_2", "legs_2", "reach_1", "heavy_1", "wings_1" }
local END = { "swarm_3", "swarm_4", "reach_2", "heavy_2", "glob_1" }
local function all(...)
	local out = {}
	for _, list in { ... } do
		table.move(list, 1, #list, #out + 1, out)
	end
	return out
end
-- name, barracks, instincts, queens. "well mixed" and "careless" armies of the same age cost about the same.
local COLONIES = {
	{ "tutorial", { sentry_mound = 1, soldier_den = 1 } },
	{ "first hour", { sentry_mound = 1, soldier_den = 2, spitter_perch = 1, beetle_stable = 1 } },
	{
		"evening",
		{ bullet_den = 2, ladybird_lodge = 1, beetle_stable = 2, spitter_perch = 2, soldier_den = 2 },
		MID,
	},
	{
		"mid, mixed",
		{ venom_school = 2, bombardier_pit = 1, wasp_nest = 1, cricket_camp = 2, weevil_bastion = 1 },
		MID,
	},
	{ "mid, bombardiers", { bombardier_pit = 7 }, MID },
	{
		"late, mixed",
		{
			stag_arena = 3,
			firefly_array = 3,
			velvet_burrow = 2,
			hornet_keep = 1,
			medic_nook = 1,
			antlion_pit = 2,
		},
		all(MID, LATE),
		{ "nettle" },
	},
	{ "late, fliers", { firefly_array = 6, dragonfly_dock = 6 }, all(MID, LATE), { "swift" } },
	{ "late, velvet", { velvet_burrow = 13 }, all(MID, LATE), { "nettle" } },
	{ "late, stags", { stag_arena = 13 }, all(MID, LATE), { "nettle" } },
	{
		"end, mixed",
		{
			hercules_forge = 5,
			moth_citadel = 4,
			mantis_shrine = 3,
			scorpion_gate = 2,
			tarantula_burrow = 3,
			banner_court = 1,
			lacewing_loft = 1,
		},
		all(MID, LATE, END),
		{ "thorn" },
	},
	{
		"end, night market",
		{
			acid_crypt = 4,
			jewel_spire = 3,
			vampire_roost = 2,
			eclipse_hall = 2,
			ambush_log = 1,
			banner_court = 1,
			tarantula_burrow = 2,
			moth_citadel = 2,
		},
		all(MID, LATE, END),
		{ "thorn" },
	},
	{
		"end, night market with peacocks",
		{
			acid_crypt = 4,
			peacock_stage = 3,
			vampire_roost = 2,
			eclipse_hall = 2,
			ambush_log = 1,
			banner_court = 1,
			tarantula_burrow = 2,
			moth_citadel = 2,
		},
		all(MID, LATE, END),
		{ "thorn" },
	},
	{ "end, wasps", { jewel_spire = 12 }, all(MID, LATE, END), { "thorn" } },
	{ "end, tarantulas", { tarantula_burrow = 18 }, all(MID, LATE, END), { "thorn" } },
	{ "end, moths", { moth_citadel = 18 }, all(MID, LATE, END), { "thorn" } },
	{ "end, titans", { centipede_vault = 12, hercules_forge = 12 }, all(MID, LATE, END), { "primordia" } },
}
local PLACES = {
	{ "TwigCamp", "twig_1" },
	{ "PebbleGarrison", "pebble_1" },
	{ "DewWell", "dew_1" },
	{ "FlowerLab", "flower_1" },
	{ "StumpFort", "stump_1" },
	{ "Picnic", "picnic" },
}

local function siege(colony, place, seed)
	local h = Harness.new({ bots = false, seed = seed })
	h:runScripts("server")
	h:advance(0.1)
	h:shared("Config/Game").EVENT_CHANCE = 0
	local p = h:join("P1", 1)
	h:advance(0.5)
	h:settle(p)
	local me = h:serverModule("Services/ColonyService").get(p)
	local Units, Bus = h:serverModule("Services/UnitService"), h:serverModule("Bus")
	local root = h:serverModule("World").root
	me.data.protectedUntil = 0
	h:request(p, "Ready")
	local mods = {}
	for _, id in colony[3] or {} do
		table.move(h:shared("Config/Research").byId[id].modifiers, 1, 9, #mods + 1, mods)
	end
	for _, id in colony[4] or {} do
		table.move(h:shared("Config/Queens").byId[id].modifiers, 1, 9, #mods + 1, mods)
	end
	me:setSource("test", mods)
	local uid = 500
	for id, count in colony[2] do
		for _ = 1, count do
			uid += 1
			me:set({ "buildings", tostring(uid) }, {
				id = id,
				x = 20 + uid * 7 % 50,
				z = 2 + uid * 5 % 20,
				rot = 0,
				built = true,
				stored = 0,
				lastTick = 0,
				worker = false,
			})
		end
	end
	Bus.buildingsChanged:Fire(me)
	h:advance(120, 0.1) -- the slowest barracks fill up, the Picnic takes note
	local function living()
		local n = 0
		for _, u in Units.sim.units do
			n += if u.alive and u.owner == me.id then 1 else 0
		end
		return n
	end
	local full, died = living(), 0
	Units.onDied(function(u)
		died += if u.owner == me.id then 1 else 0
	end)
	local land = root.territories[place]
	h:request(p, "SendArmy", "1", place)
	local least, seconds = full, 0
	while not land.owner and seconds < PATIENCE do
		h:advance(1, 0.1)
		seconds += 1
		least = math.min(least, living())
	end
	return {
		won = land.owner ~= nil,
		seconds = seconds,
		least = least / full,
		died = died / full,
		soldiers = full,
		power = Units.strength(me),
		guards = h:shared("Logic/Lineup").strength(
			land.guards
				or h:shared("Config/Territories").kinds[place == "picnic" and "Picnic" or "TwigCamp"].defenders
		),
		lineup = land.guards,
	}
end

print("won, seconds, fewest soldiers left, soldiers lost; the last two next to a full army")
for _, colony in COLONIES do
	if not colony[1]:find(STAGES, 1, true) then
		continue
	end
	local line, head = {}, nil
	for _, place in PLACES do
		if not place[1]:find(KINDS, 1, true) then
			continue
		end
		local won, seconds, least, died = 0, 0, 0, 0
		local r
		for seed = 1, SEEDS do
			r = siege(colony, place[2], seed)
			won += if r.won then 1 else 0
			seconds += r.seconds
			least += r.least
			died += r.died
		end
		head = `{colony[1]}: {r.soldiers} soldiers, strength {math.round(r.power)}`
		table.insert(
			line,
			string.format(
				"  %-15s %3d%%  %4ds  %3d%%  %4d%%",
				place[1],
				won / SEEDS * 100,
				seconds / SEEDS,
				least / SEEDS * 100,
				died / SEEDS * 100
			)
		)
		if r.lineup then
			local who = {}
			for _, row in r.lineup do
				table.insert(
					who,
					string.format(
						"%dx %s%s",
						row.count,
						row.unit,
						if row.boost then string.format(" x%.2f", row.boost) else ""
					)
				)
			end
			line[#line] ..= string.format("   strength %d: ", r.guards) .. table.concat(who, ", ")
		end
	end
	print(head .. "\n" .. table.concat(line, "\n"))
end
