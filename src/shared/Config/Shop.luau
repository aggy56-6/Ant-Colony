--!strict
-- Real-money and amber catalogue. Ids are 0 until the products exist on the Creator Dashboard; the shop hides id 0.
return {
	passes = {
		{
			key = "auto_collect",
			id = 0,
			robux = 49,
			name = "Auto Collect",
			desc = "Haulers empty every forager for you.",
			modifiers = {},
		},
		{
			key = "auto_sell",
			id = 0,
			robux = 99,
			name = "Auto Sell",
			desc = "Sell automatically above a price you choose.",
			modifiers = {},
		},
		{
			key = "double_workers",
			id = 0,
			robux = 69,
			name = "Bigger Clutches",
			desc = "+50 worker cap and double workers per chamber.",
			modifiers = {
				{ stat = "workers.cap", op = "add", value = 50 },
				{ stat = "workers.mult", op = "mult", value = 2 },
			},
		},
		{
			key = "custom_colony",
			id = 0,
			robux = 99,
			name = "Custom Colony",
			desc = "Name your colony and pick any colour and emblem.",
			modifiers = {},
		},
		{
			key = "fast_dig",
			id = 0,
			robux = 179,
			name = "Fast Diggers",
			desc = "Build twice as fast.",
			modifiers = { { stat = "build.speed", op = "mult", value = 2 } },
		},
		{
			key = "fast_mind",
			id = 0,
			robux = 199,
			name = "Quick Minds",
			desc = "Research twice as fast.",
			modifiers = { { stat = "research.speed", op = "mult", value = 2 } },
		},
		{
			key = "double_sugar",
			id = 0,
			robux = 399,
			name = "Double Sugar",
			desc = "Every sale pays double.",
			modifiers = { { stat = "income", op = "mult", value = 2 } },
		},
		{
			key = "extra_queen",
			id = 0,
			robux = 499,
			name = "Third Throne",
			desc = "+1 crowned queen.",
			modifiers = { { stat = "queen.slots", op = "add", value = 1 } },
		},
	},
	products = {
		{ key = "amber_50", id = 0, robux = 39, name = "Amber Chip", grant = { amber = 50 } },
		{ key = "amber_200", id = 0, robux = 139, name = "Amber Nugget", grant = { amber = 200 } },
		{ key = "amber_500", id = 0, robux = 319, name = "Amber Boulder", grant = { amber = 500 } },
		{ key = "amber_2000", id = 0, robux = 799, name = "Amber Hoard", grant = { amber = 2000 } },
		{
			key = "starter_pack",
			id = 0,
			robux = 99,
			name = "Starter Pack",
			once = true,
			grant = {
				sugar = 25000,
				amber = 50,
				buildings = { nursery = 2, soldier_den = 2, scent_marker_work = 1 },
			},
		},
	},
	STARTER_PACK_WINDOW = 1800, -- seconds after first join
	-- Night Market: amber-only stock, drawn at each opening.
	nightMarket = {
		slots = 6,
		pool = { -- { building id, weight, max stock }
			{ "thinking_moss", 20, 2 },
			{ "amber_seep", 14, 1 },
			{ "swap_post", 12, 1 },
			{ "tunnel_school", 8, 1 },
			{ "drummer_hall", 14, 2 },
			{ "medic_nook", 12, 1 },
			{ "velvet_burrow", 5, 1 },
			{ "banner_court", 3, 1 },
			{ "snail_shell", 20, 3 },
			{ "lost_marble", 14, 2 },
			{ "queen_statue", 8, 1 },
		} :: { { any } },
	},
	codes = {
		FIRSTDIG = { amber = 50 },
		SUGARRUSH = { sugar = 2500 },
	} :: { [string]: { amber: number?, sugar: number? } },
	welcomeGift = { amber = 25 } :: { amber: number?, sugar: number? }, -- one-time claim button on the HUD
}
