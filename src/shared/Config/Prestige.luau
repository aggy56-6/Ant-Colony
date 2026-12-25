--!strict
-- Starting over with better odds: how far one has to come, and what each level gives. The rules are in Logic/Prestige, what
-- stays and what goes field by field in the server's Data/Rebirth. `lune run tools/prestige 10` plays through all ten.

-- What a level brings on top of the boosts: buildings into the Stash and eggs for the Queens window
export type Reward = { buildings: { [string]: number }?, eggs: { [string]: number }?, title: string? }

local Prestige = {
	-- Sugar from sales since the last prestige that each one asks for, and how many times more every one after the last.
	-- Skills stay learned and boosts add up, so the same time brings far more: about 9 h of play for the first, rising
	-- gently to about 20 h.
	NEEDS = { 1e10, 4e10, 1.6e11, 6.4e11, 2.6e12, 1e13, 4e13, 1.6e14, 6.4e14, 2.6e15 },
	GROWTH = 4,
	-- One for each of the first ten levels, paid once
	ROADMAP = {
		{ eggs = { silver = 1 } },
		{ buildings = { ember_garden = 1 } },
		{ buildings = { ashwing_roost = 1 } },
		{ eggs = { golden = 1 } },
		{ buildings = { sunheart_forge = 1 } },
		{ buildings = { phoenix_nest = 1 } },
		{ eggs = { golden = 1 } },
		{ buildings = { starfall_well = 1 } },
		{ buildings = { umbra_gate = 1 } },
		{ eggs = { diamond = 1 }, buildings = { eternal_crown = 1 }, title = "Eternal Crown" },
	} :: { Reward },
	SHOW = 0.25, -- share of the way from which the interface speaks of it
	HOLD = 2, -- seconds to hold the button

	-- What a level multiplies, again and again, up to `most`
	SHOP_LUCK = { each = 1.15, most = 10 },
	QUEEN_LUCK = { each = 1.15, most = 10 },
	-- What a level adds to 1 or to nothing, for `most` levels
	INCOME = { each = 0.25, most = 100 },
	DIGGING = { each = 0.1, most = 20 },
	WORKERS = { each = 5, most = 20 }, -- at work without any chamber
	-- Sugar in the purse on the first day of the new life
	SUGAR = { first = 2500, each = 3, most = 1e7 },

	STASH = { crumb_pile = 2, egg_chamber = 2, sentry_mound = 1, soldier_den = 1 } :: { [string]: number },
	QUICK_DIGS = 8, -- the first ones of the new life are done in a second
	SHELTER = 600, -- seconds during which other players can't attack the new base
}
return Prestige
