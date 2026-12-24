--!strict
-- Starting over with better odds: how far one has to come, and what each level gives. The rules are in Logic/Prestige, what
-- stays and what goes field by field in the server's Data/Rebirth. The first one is meant to come after two to three days
-- of four hours; `lune run tools/prestige` plays through several.
local Prestige = {
	-- Sugar from sales since the last prestige that the next one asks for: FIRST, then `leap` times that, because the
	-- skills stay learned from then on, then `growth` times more each time.
	FIRST = 2e9,
	LEAP = 25,
	GROWTH = 4,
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
	MILESTONE = 5, -- a crown over the base from this level on
}
return Prestige
