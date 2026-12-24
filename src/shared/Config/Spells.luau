--!strict
-- What a crowned queen can cast from the sky, anywhere in the yard: one spell for each queen in Config/Queens (a spec
-- insists), put together from a few acts that SpellService knows. They take up what she can do in Last Ant Standing.
-- Damage is a share of an army as strong as the caster's own, spread over everybody it reaches; healing and shields are
-- shares of each soldier's own health. So a spell is worth the same at every age of a colony and never wins alone.
local Queens = require(script.Parent.Queens)

export type Part = {
	act: "strike" | "field" | "pull" | "push" | "hold" | "mend" | "shield" | "rally" | "call",
	wait: number?, -- seconds after the spell lands
	times: number?, -- so many blows, `gap` seconds apart
	gap: number?,
	damage: number?, -- share of an army like the caster's, all blows and seconds together
	most: number?, -- only so many of the toughest inside
	seconds: number?, -- how long it stays or works
	slow: number?, -- times their usual speed inside
	heal: number?, -- share of a soldier's health, all together
	shield: number?, -- share of a soldier's health
	reach: number?, -- studs somebody is pulled or pushed, altogether
	unit: string?, -- who climbs out
	count: number?,
	strength: number?, -- of all of them together, as a share of the caster's army
}
-- What comes down: "bolt" lightning, "star" one big thing, "shard" many small ones, "beam" a column of light
export type Look = "bolt" | "star" | "shard" | "beam"
export type Spell = {
	name: string,
	text: string, -- what it does, on the card
	look: Look,
	color: Color3,
	radius: number, -- studs
	line: { count: number, step: number }?, -- so many circles in a row, away from the caster's home
	helps: boolean?, -- made for one's own soldiers: aim at them
	parts: { Part },
}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local Spells = {
	DELAY = 1.5, -- seconds from the cast, when everybody sees the circle, until it lands
	REST = 240, -- seconds from one spell to the next, whichever queen casts it
	-- The rarest ones are ready a little sooner
	sooner = { Legendary = 15, Mythic = 25, Secret = 35, Divine = 45, Titan = 60 } :: { [string]: number },
	LEVEL = 0.04, -- more of everything for each of her levels after the first
	REACH = 765, -- studs from the middle of the yard one can aim at

	TOUGH = 3.5, -- health of a usual army for each point of its strength (UnitService.strength)
	LEAST = 300, -- strength that counts at least, for a queen almost without an army
	SPREAD = 3, -- the damage is shared by at least so many, so one lone soldier never takes it all
	BOSS = 0.25, -- how much of the damage a boss feels: less than its smallest reward asks for
	PICNIC = 0.35, -- and the guards of the Picnic
	BOSS_HOLD = 0.25, -- share of the time a boss is held
	PULSE = 0.5, -- seconds between two effects of a field

	SQUAD = 15, -- soldiers from which on spells are worth a lesson
	SOON = 20, -- seconds before it is ready that the counter shows up

	rally = { stats = { ["unit.damage"] = 0.25, ["unit.haste"] = 0.25 } }, -- what a rally does

	byQueen = {
		breeze = {
			name = "Gust",
			text = "Wind throws your enemies back and bruises them",
			look = "shard",
			color = rgb(150, 220, 255),
			radius = 20,
			parts = { { act = "strike", damage = 0.09 }, { act = "push", reach = 14 } },
		},
		clove = {
			name = "Harvest Sweep",
			text = "Mows enemies down and heals your soldiers there",
			look = "star",
			color = rgb(240, 190, 80),
			radius = 17,
			parts = { { act = "strike", damage = 0.09 }, { act = "mend", heal = 0.12 } },
		},
		nettle = {
			name = "Sting Rain",
			text = "Stings rain down on every enemy in the circle",
			look = "shard",
			color = rgb(160, 230, 90),
			radius = 18,
			parts = { { act = "strike", damage = 0.12, times = 6, gap = 0.3 } },
		},
		cobble = {
			name = "Shell Wall",
			text = "Shields your soldiers in the circle for 8 seconds",
			look = "star",
			color = rgb(170, 190, 220),
			radius = 24,
			helps = true,
			parts = { { act = "shield", shield = 0.25, seconds = 8 }, { act = "strike", damage = 0.04 } },
		},
		bristle = {
			name = "War Drill",
			text = "Your soldiers there hit harder and faster for 10 seconds",
			look = "beam",
			color = rgb(255, 140, 80),
			radius = 24,
			helps = true,
			parts = { { act = "rally", seconds = 10 }, { act = "strike", damage = 0.05 } },
		},
		fern = {
			name = "Root Snare",
			text = "Roots hold all enemies there for 4 seconds",
			look = "shard",
			color = rgb(90, 210, 120),
			radius = 20,
			parts = { { act = "hold", seconds = 4 }, { act = "strike", damage = 0.08 } },
		},
		sorrel = {
			name = "Old Guard",
			text = "Four old guards climb out and fight for 14 seconds",
			look = "star",
			color = rgb(225, 120, 100),
			radius = 16,
			parts = {
				{
					act = "call",
					unit = "worker_guard",
					count = 4,
					seconds = 14,
					strength = 0.16,
				},
				{ act = "strike", damage = 0.06 },
			},
		},
		marigold = {
			name = "Petal Court",
			text = "Petals heal your soldiers and slow enemies for 7 seconds",
			look = "beam",
			color = rgb(255, 190, 70),
			radius = 22,
			helps = true,
			parts = { { act = "field", heal = 0.28, slow = 0.6, damage = 0.05, seconds = 7 } },
		},
		ember = {
			name = "Fire Ring",
			text = "A ball of fire falls and the ground burns for 5 seconds",
			look = "star",
			color = rgb(255, 110, 50),
			radius = 19,
			parts = { { act = "strike", damage = 0.09 }, { act = "field", damage = 0.08, seconds = 5 } },
		},
		swift = {
			name = "Storm Rush",
			text = "A storm races over the ground and hits all in its way",
			look = "bolt",
			color = rgb(110, 180, 255),
			radius = 11,
			line = { count = 5, step = 15 },
			parts = { { act = "strike", damage = 0.17 } },
		},
		umbra = {
			name = "Unseen Strike",
			text = "One dark blow on the three toughest enemies there",
			look = "star",
			color = rgb(170, 110, 255),
			radius = 15,
			parts = { { act = "strike", damage = 0.18, most = 3 } },
		},
		sage = {
			name = "Slow Time",
			text = "All enemies there move very slowly for 9 seconds",
			look = "beam",
			color = rgb(140, 235, 215),
			radius = 30,
			parts = { { act = "field", slow = 0.3, damage = 0.09, seconds = 9 } },
		},
		thorn = {
			name = "Thorn Maze",
			text = "Thorns grow, slow enemies down and tear at them for 7 seconds",
			look = "shard",
			color = rgb(245, 80, 110),
			radius = 22,
			parts = { { act = "field", slow = 0.55, damage = 0.18, seconds = 7 } },
		},
		goldie = {
			name = "Gold Rain",
			text = "Heavy coins rain down on your enemies for 4 seconds",
			look = "shard",
			color = rgb(255, 215, 70),
			radius = 22,
			parts = { { act = "strike", damage = 0.19, times = 10, gap = 0.4 } },
		},
		aurora = {
			name = "New Dawn",
			text = "First light burns enemies and heals your soldiers",
			look = "beam",
			color = rgb(255, 165, 210),
			radius = 24,
			parts = { { act = "strike", damage = 0.13 }, { act = "mend", heal = 0.4 } },
		},
		obsidian = {
			name = "Iron Court",
			text = "Drags enemies together and crushes them. Shields your soldiers",
			look = "star",
			color = rgb(150, 160, 205),
			radius = 24,
			parts = {
				{ act = "pull", reach = 16 },
				{ act = "shield", shield = 0.2, seconds = 8 },
				{ act = "strike", damage = 0.17, wait = 1 },
			},
		},
		mirage = {
			name = "Vanishing Act",
			text = "Five mirages fight for 10 seconds, then burst",
			look = "beam",
			color = rgb(170, 250, 230),
			radius = 22,
			parts = {
				{ act = "call", unit = "flying_ant", count = 5, seconds = 10, strength = 0.18 },
				{ act = "strike", damage = 0.04 },
				{ act = "strike", damage = 0.13, wait = 10 },
			},
		},
		tempest = {
			name = "Thunderhead",
			text = "Eight bolts of lightning strike and stun your enemies",
			look = "bolt",
			color = rgb(130, 150, 255),
			radius = 24,
			parts = {
				{ act = "strike", damage = 0.21, times = 8, gap = 0.3 },
				{ act = "hold", seconds = 2.5 },
			},
		},
		solstice = {
			name = "Long Day",
			text = "A small sun burns enemies and heals your soldiers for 8 seconds",
			look = "beam",
			color = rgb(255, 235, 130),
			radius = 26,
			parts = { { act = "field", damage = 0.2, heal = 0.32, seconds = 8 } },
		},
		primordia = {
			name = "First Swarm",
			text = "Three great waves strike, and the first ants rise to fight",
			look = "star",
			color = rgb(80, 240, 210),
			radius = 28,
			parts = {
				{ act = "strike", damage = 0.21, times = 3, gap = 0.8 },
				{ act = "shield", shield = 0.2, seconds = 8 },
				{ act = "call", unit = "bullet_ant", count = 4, seconds = 14, strength = 0.12 },
			},
		},
	} :: { [string]: Spell },
}

function Spells.rest(queen: string): number
	return Spells.REST - (Spells.sooner[Queens.byId[queen].rarity] or 0)
end

-- Times what stands above, for a queen of this level.
function Spells.might(level: number): number
	return 1 + Spells.LEVEL * (math.clamp(level, 1, Queens.LEVELS) - 1)
end

-- The middles of the circles, on the ground. `fromX`, `fromZ`: the caster's home, which a row of them leads away from.
function Spells.spots(spell: Spell, x: number, z: number, fromX: number, fromZ: number): { Vector3 }
	local line = spell.line
	if not line then
		return { Vector3.new(x, 0, z) }
	end
	local way = Vector3.new(x - fromX, 0, z - fromZ)
	way = if way.Magnitude > 1 then way.Unit else Vector3.zAxis
	local out: { Vector3 } = {}
	for i = 1, line.count do
		out[i] = Vector3.new(x, 0, z) + way * ((i - (line.count + 1) / 2) * line.step)
	end
	return out
end
return Spells
