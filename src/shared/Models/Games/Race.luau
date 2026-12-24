--!strict
-- The track of the Ant Race: a sandy path through the garden, seen from the side. The ants run towards +X; the player's
-- lane is the one next to the camera. Everything comes in pieces that are used again further on.
local Kit = require(script.Parent.Parent.Kit)
local Props = require(script.Parent.Parent.World.Props)
local V, C, rgb = Vector3.new, CFrame.new, Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material

local LANES = { 9, 4.2, -0.6, -5.4, -10.2 } -- z of each
local WIDE = 26 -- of the path
local MIDDLE = -0.6
local PIECE = 60 -- studs of track in one piece of land
local SAND, LAWN = rgb(226, 188, 130), rgb(112, 178, 66)
local PETALS = { rgb(255, 120, 150), rgb(255, 255, 250), rgb(150, 130, 255), rgb(255, 170, 60) }

local Race = { LANES = LANES, PIECE = PIECE, KINDS = 3 }

-- A spectator on the bench: a big head with round eyes. Its feet are at `at`, it looks at the track.
local function fan(parent: Instance, at: CFrame, color: Color3): Model
	local m = Kit.model("Fan")
	m.WorldPivot = at
	Kit.block(m, at * C(0, 1, 0.9), V(1.6, 1.5, 2), { color = Kit.shade(color, -0.12), shadow = false })
	Kit.block(m, at * C(0, 2.3, 0), V(2.4, 2, 2), { color = color, shadow = false })
	for side = -1, 1, 2 do
		Kit.block(
			m,
			at * C(side * 0.75, 2.6, -0.9),
			V(0.7, 0.95, 0.4),
			{ color = rgb(24, 20, 26), shadow = false }
		)
		Kit.block(m, at * C(side * 0.6, 3.9, -0.2) * Angles(-0.3, 0, side * -0.4), V(0.22, 1.6, 0.22), {
			color = Kit.shade(color, -0.3),
			shadow = false,
		})
	end
	m.Parent = parent
	return m
end

-- One piece of garden, from x = 0 to PIECE. Three kinds, so that nothing repeats at once.
function Race.land(kind: number): (Model, { Model })
	local m = Kit.model("Land")
	local rng = Kit.random("race" .. kind)
	local fine = Props.fine(m)
	local fans: { Model } = {}
	local half = PIECE / 2
	Kit.block(m, C(half, -1, MIDDLE), V(PIECE, 2, WIDE), {
		color = Kit.shade(SAND, (kind - 2) * 0.025),
		material = M.Sand,
		shadow = false,
	})
	Kit.block(m, C(half, -0.8, 34), V(PIECE, 2.2, 43.2), { color = LAWN, material = M.Grass, shadow = false })
	Kit.block(m, C(half, -0.8, -48), V(PIECE, 2.2, 69), { color = LAWN, material = M.Grass, shadow = false })
	for i = 1, #LANES - 1 do -- dashes between the lanes
		for n = 0, 4 do
			Kit.block(m, C(6 + n * 12, 0.03, (LANES[i] + LANES[i + 1]) / 2), V(5, 0.08, 0.35), {
				color = Kit.shade(SAND, 0.45),
				shadow = false,
			})
		end
	end
	for n = 0, 9 do -- kerbs of pebbles
		Props.pebble(fine, C(n * 6 + 2, 0, -14.6), rng, rng:NextNumber(1.6, 3), nil)
		Props.pebble(fine, C(n * 6 + 4, 0, 13.4), rng, rng:NextNumber(1, 1.7), nil)
	end
	-- what stands behind the track, rising towards the back
	for n = 0, 5 do
		local x = n * 10 + rng:NextNumber(1, 9)
		Props.grass(m, C(x, 0, -rng:NextNumber(34, 44)), rng, rng:NextNumber(16, 26), 6)
	end
	Kit.block(m, C(half, 9, -72), V(PIECE, 22, 6), { color = rgb(74, 134, 56), material = M.Grass })
	Kit.block(m, C(half * 0.7, 20, -74), V(PIECE * 0.6, 14, 6), {
		color = rgb(86, 148, 62),
		material = M.Grass,
	})
	if kind == 1 then
		-- a bench of bark full of spectators
		Props.twig(m, V(8, 2, -20), V(46, 2, -20), 3)
		Props.twig(m, V(10, 4.6, -25), V(48, 4.6, -25), 3.4)
		for i = 0, 5 do
			local at = C(12 + i * 6.2, if i % 2 == 0 then 3.3 else 6.2, if i % 2 == 0 then -20 else -25)
			table.insert(fans, fan(m, at * Angles(0, math.pi, 0), PETALS[i % 4 + 1]))
		end
		Props.mushroom(m, C(54, 0, -24), 13, rgb(226, 66, 58), true)
	elseif kind == 2 then
		Props.daisy(m, C(10, 0, -24), rng, 20, rgb(255, 255, 250))
		Props.daisy(m, C(25, 0, -28), rng, 26, rgb(255, 150, 190))
		Props.daisy(m, C(43, 0, -23), rng, 18, rgb(255, 230, 110), rgb(150, 90, 40))
		Props.clover(m, C(34, 0, -21), rng, 9)
		Props.clover(m, C(54, 0, -21), rng, 11)
	else
		Props.acorn(m, C(12, 0, -25), 12)
		Props.mushroom(m, C(28, 0, -22), 9, rgb(240, 150, 50), true)
		Props.mushroom(m, C(35, 0, -27), 14, rgb(170, 100, 220), true)
		Props.dandelion(m, C(49, 0, -26), rng, 24, true)
	end
	for n = 0, 4 do
		Props.bloom(
			fine,
			C(n * 12 + rng:NextNumber(0, 10), 0, 17 + rng:NextNumber(0, 2)),
			2.2,
			PETALS[n % 4 + 1]
		)
		Props.grass(fine, C(n * 12 + rng:NextNumber(0, 10), 0, -17), rng, 5, 3)
	end
	return m, fans
end

-- Something to get over, or under, across every lane. x = 0 is where it begins, as in the rules.
function Race.thing(kind: string, long: number): Model
	local m = Kit.model(kind)
	local rng = Kit.random(kind)
	if kind == "pebble" then
		for _, z in LANES do
			Kit.block(m, C(long / 2, 0.6, z) * Angles(0, 0.3, 0.06), V(long, 2.1, 2.7), {
				color = rgb(136, 140, 156),
				material = M.Slate,
			})
			Kit.block(m, C(long / 2 - 0.2, 1.7, z + 0.1) * Angles(0, -0.3, 0), V(long * 0.6, 0.6, 1.6), {
				color = rgb(184, 188, 202),
				material = M.Slate,
				shadow = false,
			})
		end
	elseif kind == "log" then
		local a, b = V(long / 2, 1.2, LANES[1] + 2.6), V(long / 2, 1.2, LANES[#LANES] - 2.6)
		Kit.limb(m, a, b, 3, { color = rgb(136, 88, 54), material = M.Wood })
		for _, z in { LANES[1] + 2.65, LANES[#LANES] - 2.65 } do
			Kit.limb(m, V(long / 2, 1.2, z - 0.1), V(long / 2, 1.2, z + 0.1), 2.5, {
				color = rgb(240, 204, 150),
				shadow = false,
			})
		end
		for i = 1, #LANES - 1 do
			Kit.block(m, C(long / 2, 2.7, (LANES[i] + LANES[i + 1]) / 2), V(1.5, 0.3, 1.8), {
				color = rgb(96, 170, 62),
				material = M.Grass,
				shadow = false,
			})
		end
	elseif kind == "puddle" then
		local deep = LANES[1] - LANES[#LANES] + 5
		Kit.block(m, C(long / 2, 0.02, MIDDLE), V(long + 1.2, 0.1, deep + 1.4), {
			color = Kit.shade(SAND, -0.32),
			material = M.Sand,
			shadow = false,
		})
		Kit.block(m, C(long / 2, 0.07, MIDDLE), V(long, 0.12, deep), {
			color = rgb(56, 156, 236),
			reflectance = 0.1,
			shadow = false,
		})
		for i = 1, 7 do
			Kit.block(
				m,
				C(rng:NextNumber(2, long - 2), 0.16, LANES[(i - 1) % 5 + 1] + rng:NextNumber(-1.6, 1.6)),
				V(rng:NextNumber(1.2, 2.6), 0.06, 0.4),
				{ color = rgb(206, 238, 255), shadow = false }
			)
		end
	else -- a spider on its thread for every lane
		for i, z in LANES do
			local at = C(long / 2, 4.6, z)
			local shade = if i == 1 then 0 else -0.1
			Kit.block(m, at * C(0, 13, 0), V(0.16, 23, 0.16), { color = rgb(250, 250, 255), shadow = false })
			Kit.block(
				m,
				at * C(0.3, 1.2, 0),
				V(2.5, 2.4, 2.5),
				{ color = Kit.shade(rgb(108, 56, 140), shade) }
			)
			Kit.block(m, at * C(-1, 0.4, 0), V(1.7, 1.5, 1.9), { color = Kit.shade(rgb(78, 38, 106), shade) })
			for side = -1, 1, 2 do
				Kit.block(m, at * C(-1.8, 0.6, side * 0.45), V(0.3, 0.6, 0.5), {
					color = rgb(255, 80, 80),
					material = M.Neon,
					shadow = false,
				})
				for leg = -1, 1 do
					Kit.block(
						m,
						at * C(leg * 0.9 - 0.3, 0.2, side * 1.9) * Angles(side * 0.75, 0, 0),
						V(0.3, 0.3, 2.2),
						{ color = rgb(58, 30, 80), shadow = false }
					)
				end
			end
		end
	end
	return m
end

-- A cube of sugar with its glow.
function Race.sugar(): Model
	local m = Kit.model("Sugar")
	Kit.block(m, C(), V(1.7, 1.7, 1.7), { color = rgb(255, 255, 255), shadow = false })
	Kit.block(m, C(), V(2.3, 2.3, 2.3), {
		color = rgb(255, 226, 110),
		material = M.Neon,
		transparency = 0.7,
		shadow = false,
	})
	return m
end

-- Two posts of twig with cloth between them, and the chequered line on the ground.
function Race.gate(finish: boolean): Model
	local m = Kit.model(if finish then "Finish" else "Start")
	local near, far = LANES[1] + 4.4, LANES[#LANES] - 4.4
	for _, z in { near, far } do
		Props.twig(m, V(0, 0, z), V(0, 15, z), 1.5)
		Kit.ball(m, C(0, 16, z), 2.6, { color = rgb(255, 196, 60), material = M.Neon, shadow = false })
	end
	local count = 10
	local step = (near - far) / count
	for i = 0, count - 1 do
		local z = far + (i + 0.5) * step
		for row = 0, 1 do
			local dark = (i + row) % 2 == 0
			local color = if finish
				then (if dark then rgb(34, 30, 40) else rgb(255, 255, 255))
				elseif dark then rgb(66, 190, 70)
				else rgb(255, 255, 255)
			Kit.block(m, C(0, 12.6 - row * 1.6, z), V(0.4, 1.6, step), { color = color, shadow = false })
			Kit.block(m, C(row * 1.6 - 0.8, 0.05, z), V(1.6, 0.14, step), { color = color, shadow = false })
		end
	end
	return m
end
return Race
