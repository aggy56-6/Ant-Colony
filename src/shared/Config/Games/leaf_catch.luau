--!strict
-- "Leaf Catch": run left and right with a basket and catch what falls out of the tree, but not the rain.
-- Lengths in studs, speeds in studs a second, times in seconds. The rules are in Logic/Games/leaf_catch.
return {
	seconds = 60,
	tiers = { 0, 900, 1200, 1650, 2500 }, -- measured with `lune run tools/games`
	half = 24, -- of the ground, from the middle to either side
	speed = 34,
	push = 240, -- how quickly she is at that speed
	reach = 4, -- how far beside her something still lands in the basket
	basket = 6, -- its height over the ground
	top = 32, -- where things start to fall
	-- worth: points; from, weight: share of the time from which it falls, and how often; fall: times the usual speed
	things = {
		seed = { worth = 10, from = 0, weight = 6, fall = 1 },
		leaf = { worth = 20, from = 0.06, weight = 4, fall = 0.72, sway = 5, swing = 1.5 },
		gold = { worth = 50, from = 0.2, weight = 1, fall = 1.25 },
	},
	fall = { from = 11, to = 21 }, -- speed at the start and at the end
	every = { from = 1.05, to = 0.52 }, -- seconds between two good things
	rain = { from = 0.12, every = { from = 2.4, to = 0.95 }, fall = 1.15, stun = 0.8, near = 12 },
	-- caught in a row: from here on everything counts this many times; a raindrop starts it again
	streak = { { from = 8, times = 2 }, { from = 20, times = 3 } },
	shower = { lasts = 7, every = 0.24 }, -- the last seconds: gold only, and no rain
}
