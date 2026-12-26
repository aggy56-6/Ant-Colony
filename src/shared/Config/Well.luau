--!strict
-- The wishing well beside the shop: coins for Sugar or Amber, and each one makes the next restock a little luckier for
-- everybody in the yard. It is there for whoever has more Sugar than the shop can use. Rules in Logic/Well.
local Kiosks = require(script.Parent.Kiosks)

return {
	NAME = "Wishing Well",
	SPOT = Kiosks.SPOTS.well, -- in the market's frame; its front is towards -Z
	REACH = 45, -- studs from it within which one can throw
	CLEAR = 34, -- studs around it without tall grass: the camera flies there
	AMBER = 4, -- a coin, always
	-- The first coin of a restock costs `hours` of income, but always between these two shares of the Sugar at hand, so
	-- that nobody with Sugar finds it out of reach. Never less than `least` Sugar or `floor` hours of income, or an empty
	-- purse would make wishes free. Each further one costs `grows` times as much, until the shop restocks.
	SUGAR = { least = 2000, hours = 0.035, purse = { 0.01, 0.035 }, floor = 0.007, grows = 1.15 },
	-- How much likelier finds and treasures get: `coins` coins bring half of `most`, twice as many two thirds of it.
	-- So ten coins double them, and more always helps, but less and less.
	LUCK = { most = 3, coins = 20 },
	BIG = 10, -- every so many coins of the yard the well lights up
}
