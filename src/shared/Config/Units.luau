--!strict
-- Unit stats. hp and dps rise together so equal-tier duels last roughly 8-20 s; higher tiers win by quality.
-- Ground melee can't reach fliers: spitters, venom adepts and other fliers answer them.
local Types = require(script.Parent.Parent.Types)

-- id, name, class, tier, hp, damage, cooldown, range, speed, radius, splash, air, ground, projectile, heal, model, scale
-- stylua: ignore start
local rows: { { any } } = {
	{ "worker_guard", "Guard Ant", "infantry", 1, 100, 10, 0.8, 4, 15, 1.2, 0, false, true, "melee", 0, "ant", 0.9 },
	{ "soldier", "Soldier Ant", "infantry", 1, 170, 16, 0.8, 4, 14, 1.4, 0, false, true, "melee", 0, "soldier", 1 },
	{ "spitter", "Acid Spitter", "infantry", 2, 80, 26, 1.6, 34, 12, 1.3, 0, true, true, "spit", 0, "spitter", 1 },
	{ "ground_beetle", "Ground Beetle", "heavy", 2, 650, 38, 1.0, 5, 20, 2.4, 0, false, true, "melee", 0, "beetle", 1 },
	{ "bullet_ant", "Bullet Ant", "heavy", 3, 1000, 95, 1.4, 5, 13, 2.4, 0, false, true, "sting", 0, "bullet", 1.5 },
	{ "drummer", "War Drummer", "support", 3, 700, 20, 1.2, 5, 14, 1.8, 0, false, true, "melee", 0, "drummer", 1.3 },
	{ "flying_ant", "Winged Ant", "flying", 3, 700, 60, 0.9, 16, 26, 1.8, 0, true, true, "spit", 0, "alate", 1.2 },
	{ "ladybird", "Ladybird", "heavy", 3, 1400, 75, 1.0, 5, 14, 2.2, 0, false, true, "melee", 0, "ladybird", 1.2 },
	{ "medic", "Medic Ant", "support", 4, 600, 0, 1.5, 14, 16, 1.4, 0, false, false, "spit", 60, "medic", 1.1 },
	{ "venom_adept", "Venom Adept", "infantry", 4, 800, 55, 0.7, 22, 15, 1.4, 0, true, true, "spit", 0, "spitter", 1.25 },
	{ "bombardier", "Bombardier Beetle", "artillery", 4, 480, 190, 2.6, 52, 11, 2.2, 8, false, true, "glob", 0, "bombardier", 1.2 },
	{ "wasp", "Paper Wasp", "flying", 5, 950, 95, 0.8, 14, 34, 2, 0, true, true, "sting", 0, "wasp", 1.3 },
	{ "cricket", "Field Cricket", "infantry", 5, 1300, 150, 0.8, 6, 26, 2, 0, false, true, "melee", 0, "cricket", 1.3 },
	{ "weevil", "Armored Weevil", "heavy", 5, 2600, 170, 1.1, 7, 13, 2.6, 0, false, true, "melee", 0, "weevil", 1.5 },
	{ "velvet_ant", "Velvet Ant", "heavy", 5, 2400, 170, 1.1, 6, 16, 2.4, 0, false, true, "sting", 0, "velvet", 1.6 }, -- fliers cannot target it, see Sim
	{ "bumblebee", "Bumblebee", "flying", 6, 1150, 165, 1.0, 15, 28, 2.4, 4, true, true, "sting", 0, "bumblebee", 1.5 },
	{ "antlion", "Antlion", "artillery", 6, 900, 420, 2.6, 56, 11, 2.6, 9, false, true, "glob", 0, "antlion", 1.5 },
	{ "lacewing", "Lacewing", "flying", 6, 1100, 0, 1.5, 16, 28, 2, 0, false, false, "spit", 160, "lacewing", 1.4 },
	{ "hornet", "Hornet", "flying", 6, 1300, 190, 1.1, 16, 32, 2.4, 5, true, true, "sting", 0, "wasp", 1.7 },
	{ "dragonfly", "Dragonfly", "flying", 6, 1900, 240, 0.8, 20, 42, 3, 0, true, true, "spit", 0, "dragonfly", 1.6 },
	{ "stag_beetle", "Stag Beetle", "heavy", 7, 4200, 380, 1.3, 7, 15, 3.6, 5, false, true, "melee", 0, "stag", 1.7 },
	{ "firefly", "Firefly Lancer", "flying", 7, 3400, 300, 0.7, 28, 28, 2.2, 0, true, true, "beam", 0, "firefly", 1.5 },
	{ "banner_major", "Banner Major", "support", 7, 5200, 180, 1.2, 6, 14, 3, 0, false, true, "melee", 0, "major", 1.8 },
	{ "scorpion", "Scorpion", "artillery", 8, 4600, 900, 2.6, 60, 12, 4, 10, true, true, "glob", 0, "scorpion", 1.7 },
	{ "mantis", "Mantis", "heavy", 8, 7500, 820, 1.0, 10, 20, 3.6, 0, true, true, "melee", 0, "mantis", 1.7 },
	{ "tarantula", "Tarantula", "heavy", 9, 13500, 1250, 1.2, 9, 17, 5, 8, false, true, "sting", 0, "spider", 1.8 },
	{ "emperor_moth", "Emperor Moth", "flying", 9, 15000, 1500, 1.5, 24, 24, 5, 12, true, true, "spit", 0, "moth", 2 },
	{ "hercules", "Hercules Beetle", "heavy", 10, 26000, 2400, 1.2, 11, 15, 5.5, 8, true, true, "melee", 0, "hercules", 2.2 },
	{ "centipede", "Giant Centipede", "titan", 11, 60000, 4200, 1.1, 14, 13, 7, 12, true, true, "sting", 0, "centipede", 2.4 },
	-- bosses and event enemies; never hatched by players
	{ "termite", "Termite Raider", "infantry", 3, 380, 34, 0.9, 5, 15, 1.4, 0, false, true, "melee", 0, "termite", 1.1 },
	{ "termite_gunner", "Nasute Termite", "infantry", 4, 320, 60, 1.4, 32, 13, 1.4, 0, true, true, "spit", 0, "termite", 1.25 },
	{ "boss_mantis", "The Old Mantis", "titan", 12, 250000, 2600, 1.6, 18, 8, 10, 12, true, true, "melee", 0, "mantis", 5 },
	{ "boss_wasp_queen", "Wasp Matriarch", "titan", 12, 180000, 2200, 1.4, 30, 12, 9, 10, true, true, "sting", 0, "wasp", 5.5 },
	{ "boss_termite_king", "Termite King", "titan", 12, 220000, 2000, 1.8, 14, 8, 10, 16, true, true, "melee", 0, "termite", 6 },
}
-- stylua: ignore end

local Units = {
	list = {} :: { Types.UnitDef },
	byId = {} :: { [string]: Types.UnitDef },
	index = {} :: { [string]: number }, -- network id; append new rows to keep these stable within a version

	-- Auras units carry themselves. Same-id auras don't stack.
	auras = {
		drummer = { radius = 25, stat = "unit.range", pct = 0.15 },
		banner_major = { radius = 25, stat = "unit.damage", pct = 0.2 },
	} :: { [string]: { radius: number, stat: string, pct: number } },
	noAirTarget = { velvet_ant = true } :: { [string]: boolean }, -- fliers can't target these

	-- Behaviour shared by every unit. Distances in studs, times in seconds.
	combat = {
		aggro = 30, -- marching units notice enemies this close
		leash = 40, -- how far a unit strays from its post, or from where a chase began
		notice = 14, -- garrisons pick fights this far outside their territory's edge
		detour = 26, -- marchers keep this far outside territories they were not sent to
		spitSpeed = 75,
		globSpeed = 50,
		splashShare = 0.5, -- damage to units near the one that was hit
		guardHeal = 0.12, -- of max health per second, once intruders are gone
		homeHeal = 0.05, -- same, for soldiers resting at their own mound
		restDelay = 5, -- seconds without a fight before healing
	},
	turret = { damage = 80, cooldown = 1.2, range = 48 }, -- each Thorn Tower; it cannot be destroyed
}
for i, r in rows do
	local def: Types.UnitDef = {
		id = r[1],
		name = r[2],
		class = r[3],
		tier = r[4],
		hp = r[5],
		damage = r[6],
		cooldown = r[7],
		range = r[8],
		speed = r[9],
		radius = r[10],
		splash = if r[11] > 0 then r[11] else nil,
		hitsAir = r[12],
		hitsGround = r[13],
		projectile = r[14],
		heal = if r[15] > 0 then r[15] else nil,
		model = r[16],
		scale = r[17],
	}
	Units.list[i] = def
	Units.byId[def.id] = def
	Units.index[def.id] = i
end
return Units
