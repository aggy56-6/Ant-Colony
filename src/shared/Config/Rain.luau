--!strict
-- The Amber Rain, the yard's minigame while the "shower" event runs: tokens fall in waves, everybody runs for them, and at
-- the end they become Amber. Tokens are only points; all the Amber there is to win stands under `pay`.
export type Kind = {
	id: string,
	worth: number, -- tokens
	weight: number, -- of 100 that fall; 0 = comes on its own times
	life: number, -- seconds it lies there
	warn: number, -- seconds before it lands that everyone knows where
}
-- From `from` until the next row's: `rate` tokens a second for each player, `big` = the share of big ones is multiplied.
export type Wave = { from: number, rate: number, big: number, name: string?, jackpots: { number }? }

return {
	kinds = {
		{ id = "small", worth = 1, weight = 88, life = 11, warn = 1 },
		{ id = "big", worth = 5, weight = 12, life = 13, warn = 1.3 },
		{ id = "jackpot", worth = 25, weight = 0, life = 15, warn = 4 }, -- everybody who gets there has it, not only the first
	} :: { Kind },
	-- Seconds since the event began; its length is in Config/Events. `jackpots` = when they show up, one for each group.
	waves = {
		{ from = 4, rate = 5.4, big = 1, name = "Here it comes!" },
		{ from = 27, rate = 1.4, big = 1 },
		{ from = 31, rate = 7.4, big = 1, name = "More!", jackpots = { 40 } },
		{ from = 55, rate = 1.4, big = 1 },
		{ from = 59, rate = 9.4, big = 1.2, name = "Even more!", jackpots = { 68 } },
		{ from = 82, rate = 1, big = 1 },
		{ from = 86, rate = 13, big = 1.5, name = "FINALE! Grab it all!", jackpots = { 87, 96 } },
		{ from = 104, rate = 0, big = 1 },
	} :: { Wave },
	fall = {
		near = 5, -- studs from a player
		far = 62,
		jackpotNear = 28,
		jackpotFar = 55,
		group = 130, -- players closer than this share a jackpot
		yard = 900, -- half the width of the ground they may land on
	},
	touch = 7.5, -- studs at which running past is enough
	reach = 28, -- the same as the server sees it: sprinters are ahead of their own news
	perSecond = 12, -- tokens one player can pick up, whatever their device claims
	pay = {
		-- Amber for one's own tokens: each ^ power, so every token counts but the first ones most. About 7 for somebody
		-- who strolls (170), 12 for an ordinary runner (400), the most only for the very best (1050).
		each = 0.25,
		power = 0.65,
		most = 23,
		goal = 145, -- worth the whole yard must collect, for each player there at the start
		bonus = 5, -- Amber for everybody who helped, when it does
		helped = 8, -- worth that counts as helping
	},
	top = 3, -- collectors named on the card
}
