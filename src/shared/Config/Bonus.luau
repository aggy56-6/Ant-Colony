--!strict
-- Small Amber for playing: drops that land on a player's own ground, and the first place captured each day.
return {
	FIRST_LAND = 10, -- the first capture of a UTC day
	drops = {
		perDay = 20,
		first = { 60, 150 }, -- seconds after joining, at random between the two
		after = 30, -- at least so many seconds after the first lessons
		gap = { 180, 360 }, -- after one was picked up or faded
		stay = 150, -- seconds before it fades
		reach = 40, -- studs from the player to the drop
		walk = 50, -- it lands at least this far from the player, if there is room
		settle = 1, -- seconds before it can be taken, while it falls
		amounts = { { amber = 1, weight = 60 }, { amber = 2, weight = 30 }, { amber = 5, weight = 10 } },
	},
}
