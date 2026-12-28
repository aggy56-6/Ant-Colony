--!strict
-- Where each chamber of the Instinct Tree lies, and the winding tunnels between them. Every branch is a nest of its own,
-- dug outwards from a heart at (0, 0); x grows to the right and y downwards, in interface pixels at normal zoom.
-- `tests/unit/research_layout.spec.luau` checks that chambers and their names keep clear of each other and of every tunnel.
local Research = require(script.Parent.Research)

export type Place = {
	x: number,
	y: number,
	bend: number?, -- how far the tunnel leading here swings sideways, as a share of its length; negative = the other way
	big: boolean?, -- a grand chamber, for what unlocks a building or a feature
}

local ResearchLayout = {
	HEART = 74, -- radius of the heart
	SMALL = 42, -- of a chamber
	BIG = 58,
	STEP = 17, -- distance between two points of a tunnel
	-- the name under a chamber
	LABEL_WIDTH = 158,
	LABEL_BELOW = 66, -- from the chamber's edge down
}

local function at(x: number, y: number, bend: number?): Place
	return { x = x, y = y, bend = bend }
end
local places: { [string]: Place } = {
	-- FORAGING grows upwards like a plant: roots left and right, a crown of rare foragers on top
	forage_1 = at(0, -190, 0.1),
	forage_2 = at(-80, -370, -0.14),
	forage_3 = at(50, -540, 0.14),
	haul_1 = at(-130, -690, 0.14),
	haul_2 = at(-340, -700, -0.12),
	unlock_moonwell = at(270, -640, -0.14),
	unlock_frostweb = at(490, -710, 0.12),
	unlock_sunstone = at(720, -650, 0.14),
	unlock_stormglass = at(900, -480, 0.12),
	unlock_dream = at(930, -250, 0.12),
	unlock_elder = at(870, -10, 0.12),
	luck_1 = at(-230, -150, -0.14),
	clover_1 = at(-95, 150, 0.14),
	luck_2 = at(-290, -345, -0.14),
	clover_2 = at(-575, -540, -0.14),
	luck_3 = at(-330, -520, 0.12),
	restock_1 = at(-430, -190, -0.14),
	restock_2 = at(-520, -370, 0.14),
	trade_1 = at(215, -170, 0.14),
	trade_2 = at(270, -350, 0.14),
	auto_buy = at(500, -440, -0.16),
	crates_1 = at(270, 60, 0.16),
	crates_2 = at(240, 250, 0.16),
	granary_2 = at(450, -110, -0.16),
	granary_3 = at(650, -210, 0.16),
	offline_1 = at(460, 130, 0.14),
	offline_2 = at(660, 70, -0.14),
	pantry_1 = at(-230, 80, -0.14),
	pantry_2 = at(-430, 40, 0.14),
	pantry_3 = at(-630, -60, -0.12),
	-- SWARM spreads like cracks from a blow; the pacts curl round it like a centipede
	bite_1 = at(-210, -40, 0.14),
	bite_2 = at(-390, -130, -0.14),
	bite_3 = at(-580, -60, 0.14),
	mantis_pact = at(-790, -150, -0.14),
	tarantula_pact = at(-980, 10, 0.14),
	moth_pact = at(-920, 240, 0.12),
	hercules_pact = at(-690, 320, 0.12),
	centipede_pact = at(-450, 280, 0.12),
	army_2 = at(-70, -230, -0.14),
	army_3 = at(-230, -360, 0.14),
	army_4 = at(-90, -510, 0.16),
	war_table = at(130, -570, -0.12),
	auto_conquer = at(370, -520, 0.14),
	swarm_1 = at(160, -200, 0.14),
	swarm_2 = at(330, -300, -0.14),
	swarm_3 = at(530, -290, 0.14),
	swarm_4 = at(720, -390, -0.14),
	shell_1 = at(60, 210, -0.14),
	shell_2 = at(-130, 300, 0.14),
	shell_3 = at(-240, 460, 0.14),
	heavy_1 = at(250, 260, -0.14),
	heavy_2 = at(140, 430, 0.14),
	wings_1 = at(440, 330, 0.14),
	glob_1 = at(630, 420, -0.14),
	legs_1 = at(250, 10, 0.12),
	legs_2 = at(450, -70, 0.14),
	reach_1 = at(440, 120, -0.14),
	reach_2 = at(640, 160, 0.14),
	-- COLONY hangs down from the heart like the storeys of a palace, the royal rooms in the middle
	royal_court = at(0, 230, 0.1),
	queen_luck_1 = at(-40, 600, -0.14),
	perfume_1 = at(30, 430, 0.14),
	queen_luck_2 = at(50, 780, 0.14),
	perfume_2 = at(185, 675, 0.14),
	queen_slot = at(-40, 960, -0.14),
	mind_1 = at(-210, 140, 0.14),
	mind_2 = at(-190, 330, -0.14),
	mind_3 = at(-250, 510, 0.14),
	mind_4 = at(-230, 690, -0.14),
	crowd_1 = at(-250, -50, -0.14),
	crowd_2 = at(-450, 20, 0.14),
	crowd_3 = at(-640, -60, -0.14),
	crowd_4 = at(-830, -200, 0.14),
	bunk_1 = at(-830, 10, 0.14),
	majors_1 = at(-440, 210, 0.14),
	majors_2 = at(-630, 180, -0.14),
	dig_1 = at(250, -70, 0.14),
	dig_2 = at(450, -20, -0.14),
	dig_3 = at(640, 40, 0.14),
	cheap_land = at(260, -260, 0.14),
	tinkering = at(470, -220, 0.12),
	tinker_2 = at(680, -180, 0.14),
	treaty_1 = at(200, 130, -0.14),
	council = at(410, 180, -0.14),
	conquer_1 = at(230, 330, 0.14),
	conquer_2 = at(230, 510, 0.14),
	seize_1 = at(410, 400, -0.14),
	split_claims = at(600, 450, 0.14),
	stride_1 = at(-80, -210, -0.14),
	stride_2 = at(80, -350, 0.14),
	tasks_1 = at(-270, -260, 0.14),
	tasks_2 = at(-470, -210, -0.14),
}
for _, def in Research.list do
	local place = places[def.id]
	if place then
		place.big = #def.unlocks > 0
	end
end
ResearchLayout.places = places

function ResearchLayout.radius(id: string?): number
	local place = if id then places[id] else nil
	return if not place
		then ResearchLayout.HEART
		elseif place.big then ResearchLayout.BIG
		else ResearchLayout.SMALL
end

-- Points `STEP` apart along the tunnel that leads to `id`, from the middle of one chamber to the middle of the other.
-- Without `from` it starts at the heart.
function ResearchLayout.tunnel(id: string, from: string?): { Vector2 }
	local goal, source = places[id], if from then places[from] else nil
	local b = Vector2.new(goal.x, goal.y)
	local a = if source then Vector2.new(source.x, source.y) else Vector2.zero
	local along = b - a
	local side = Vector2.new(-along.Y, along.X) * (goal.bend or 0.12)
	-- a slack S: one big swing, and a smaller one back just before the end
	local c1, c2 = a + along * 0.3 + side * 1.5, a + along * 0.72 - side * 0.45
	local function curve(t: number): Vector2
		local s = 1 - t
		return a * (s * s * s) + c1 * (3 * s * s * t) + c2 * (3 * s * t * t) + b * (t * t * t)
	end
	local out = { a }
	local last, walked = a, 0
	for i = 1, 100 do
		local p = curve(i / 100)
		walked += (p - last).Magnitude
		last = p
		if walked >= ResearchLayout.STEP then
			walked -= ResearchLayout.STEP
			table.insert(out, p)
		end
	end
	return out
end
return ResearchLayout
