--!strict
-- The mound behind a player's base grows with the colony: `at` finished buildings bring a stage. A new player has about
-- 5 after the first minutes, 10 after a quarter of an hour and 20 after an hour. Models/ColonyMound has a piece for each.
return {
	at = { 0, 5, 10, 20, 35 },
	-- Seconds a mound keeps its size after losing buildings: something from the Stash is often put back at once.
	KEEP = 20,
}
