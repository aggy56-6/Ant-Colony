--!strict
-- The base in the trailer: the same in every take. x and z are studs from the plot's centre (-Z looks at the Picnic), rot
-- as in Logic/Grid: 0 faces the Picnic, each step a quarter turn clockwise.
-- Kept free: the lane down the middle to the gate, the avenue at x = -38 and its turn, where the camera flies.
export type Spot = { id: string, x: number, z: number, rot: number }

local V = {} :: { Spot }
local function put(id: string, x: number, z: number, rot: number)
	table.insert(V, { id = id, x = x, z = z, rot = rot })
end

-- west of the avenue, facing it
put("berry_patch", -50, -72, 1)
put("aphid_ranch", -50, -50, 1)
put("honeypot_vault", -52, -26, 1)
put("glowworm_den", -53, 0, 1)
put("pollen_hive", -51, 26, 1)
-- east of it
put("mushroom_block", -18, -32, 3)
put("fungus_garden", -24, -6, 3)
-- the inside of the turn
put("nectar_spring", 6, 12, 2)
put("crystal_grotto", 28, 12, 2)
-- the outside of the turn
put("spiral_mound", -36, 54, 0)
put("queens_court", -8, 58, 0)
put("acorn_manor", 18, 62, 0)
put("root_tower", 42, 60, 0)
-- the back row, tall
put("pinecone_spire", -74, 74, 0)
put("royal_hive", 74, 74, 0)
-- barracks on the east side
put("soldier_den", 28, -78, 0)
put("soldier_den", 42, -78, 0)
put("beetle_stable", 58, -78, 0)
put("beetle_stable", 76, -78, 0)
put("bombardier_pit", 32, -58, 3)
put("bombardier_pit", 52, -58, 3)
put("bullet_den", 72, -58, 3)
put("bullet_den", 32, -36, 3)
put("ladybird_lodge", 52, -38, 3)
put("venom_school", 72, -38, 3)
put("weevil_bastion", 34, -14, 3)
put("wasp_nest", 56, -16, 3)
put("stag_arena", 78, -14, 3)
put("wing_roost", 60, 12, 3)
put("stag_arena", 80, 14, 3)
put("cricket_camp", 62, 36, 3)
-- a second row behind the avenue
put("mound_house", -76, -66, 1)
put("clay_flats", -76, -42, 1)
put("seed_mill", -74, -18, 1)
put("moonwell", -78, 8, 1)
put("pupa_hall", -76, 36, 1)
-- small things along the ways
put("toadstool", -47, -84, 0)
put("daisy", -29, -84, 0)
put("pebble_lamp", -46, -38, 0)
put("pebble_lamp", -46, -14, 0)
put("pebble_lamp", -46, 14, 0)
put("clover", -30, -52, 0)
put("daisy", 14, -84, 0)
put("daisy", -14, -84, 0)
put("lost_marble", -84, -84, 0)
put("queen_statue", 0, 84, 0)

return {
	list = V,
	byHand = { "seed_mill", "soldier_den", "seed_cache" }, -- placed in front of the camera, before the rest
}
