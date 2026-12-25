--!strict
-- The wishing well beside the shop: coins for Sugar or Amber, and each one makes the next restock a little luckier for
-- everybody in the yard. It is there for whoever has more Sugar than the shop can use. Rules in Logic/Well.
return {
	NAME = "Wishing Well",
	SPOT = CFrame.new(-68, 0, -32) * CFrame.Angles(0, -0.75, 0), -- in the market's frame; its front is towards -Z
	REACH = 45, -- studs from it within which one can throw
	CLEAR = 34, -- studs around it without tall grass: the camera flies there
	AMBER = 5, -- a coin, always
	-- The first coin of a restock costs the most of these: a share of an hour's income, a share of the Sugar at hand, and
	-- the floor. Each further one costs `grows` times as much, until the shop restocks.
	SUGAR = { least = 2500, hours = 0.12, purse = 0.02, grows = 1.22 },
	-- `coins` coins bring half of `most`, twice as many two thirds of it: more always helps, but less and less.
	LUCK = { most = 1, coins = 45 },
	BIG = 10, -- every so many coins of the yard the well lights up
}
