--!strict
-- The gift beside every player's gate, for members of the game's Roblox group. GroupGiftService decides, World/GroupGift
-- draws it, UI/GroupCard asks people to join.
export type Prize = { amber: number?, boost: string?, seconds: number?, building: string? }

return {
	-- The group's own id: the number in its link, roblox.com/communities/<id>. 0 = the group that owns the game, if one
	-- does. Without either the gift isn't in the published game; in Studio it is, and everybody counts as a member.
	GROUP = 88437849,
	PLACE = 99813846422853, -- the game's page, roblox.com/games/<id>; the launch check compares it

	FIRST = 300, -- seconds from the first visit with it to the first gift
	WAIT = 1800, -- and between two, also while away
	REACH = 30, -- studs from which it opens
	AT = Vector3.new(16.5, 0, -113), -- on the plot: by the gate post, in view of whoever arrives; the yard is clear there
	TURN = 0.55, -- radians, towards them

	-- `hours` of the colony's income, `sugar` at least
	first = {
		sugar = 5000,
		hours = 0.5,
		prizes = {
			{ amber = 75 },
			{ building = "pebble_mine" },
			{ boost = "sugar", seconds = 1800 },
		} :: { Prize },
	},
	later = {
		sugar = 500,
		hours = 8 / 60,
		one = { -- of these
			{ weight = 40, prize = { amber = 8 } },
			{ weight = 20, prize = { boost = "sugar", seconds = 600 } },
			{ weight = 20, prize = { boost = "speed", seconds = 600 } },
			{ weight = 20, prize = { boost = "dig", seconds = 600 } },
		} :: { { weight: number, prize: Prize } },
	},
}
