--!strict
-- "Tunnel Dash": dig down through three columns of soil, hop to the side of rocks, eat what lies on the way, and stay
-- ahead of the mole. Lengths in studs, speeds in studs a second, times in seconds. The rules are in Logic/Games/tunnel_dash.
return {
	seconds = 75, -- whoever is not caught by then has reached the treasure chamber
	tiers = { 0, 500, 1000, 1700, 2150 }, -- measured with `lune run tools/games`
	column = 8, -- how wide one is
	hop = 62, -- speed sideways
	speed = { from = 13, to = 34, gain = 34 }, -- at the start and at the end; how quickly she is at it again after a bump
	bump = 0.5, -- seconds she stands still after running into something
	-- the mole: its lead at the start and at most; it is slower than she is, but does not bump into anything
	mole = { start = 24, most = 28, share = 0.86 },
	rows = { first = 34, from = 11.5, to = 9.5 }, -- studs between two rows of things
	-- share of the way from which there are two rocks in a row, and worms, and how often in ten rows
	hard = { rock = 6, two = 0.1, twos = 5, worm = 0.3, worms = 3, crawl = 0.75 },
	seed = 5,
	gem = 25,
	gems = 7, -- one in this many rows
	depth = 2, -- studs for a point
	bottom = 250, -- points for getting to the end
}
