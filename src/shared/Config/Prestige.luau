--!strict
-- Starting over with better odds: how far one has to come, and what each level gives. The rules are in Logic/Prestige, what
-- stays and what goes field by field in the server's Data/Rebirth. `lune run tools/prestige 10` plays through all ten.

-- What a level brings on top of the boosts: buildings into the Stash and eggs for the Queens window
export type Reward = { buildings: { [string]: number }?, eggs: { [string]: number }? }

local Prestige = {
	-- Sugar from sales since the last prestige that each one asks for, and how many times more every one after the last.
	-- Skills stay learned and boosts add up, so the same time brings far more. Four bots needed 8 to 10 h of play for the
	-- first, one that went on 6 to 17 h for each of the others; luck with the shop moves a single one by half.
	NEEDS = { 5e9, 3e10, 1.1e11, 5e11, 4e12, 4e13, 2.5e14, 3e15, 1.2e16, 2.5e16 },
	GROWTH = 1.15, -- a full yard earns evenly, so from there on time grows nearly as fast as the price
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
		{ eggs = { diamond = 1 }, buildings = { eternal_crown = 1 } },
	} :: { Reward },
	SHOW = 0.25, -- share of the way from which the interface speaks of it
	HOLD = 2, -- seconds to hold the button

	-- What a level multiplies, again and again, up to `most`
	SHOP_LUCK = { each = 1.5, most = 1000 }, -- where that leads: Config/Rarity
	QUEEN_LUCK = { each = 1.56, most = 86 }, -- the tenth level is the last to add any, or refunds would pay for invites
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
