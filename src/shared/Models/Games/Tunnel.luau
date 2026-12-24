--!strict
-- Under the ground for Tunnel Dash: three columns of loose soil between dark walls, what lies in them, and the mole. The
-- way down leads towards -Z, away from the camera.
local Kit = require(script.Parent.Parent.Kit)
local Props = require(script.Parent.Parent.World.Props)
local V, C, rgb = Vector3.new, CFrame.new, Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material

local PIECE = 8 -- studs of depth in one slice
local Tunnel = { PIECE = PIECE }

export type Slice = { model: Model, soil: { Part } } -- left, middle, right

-- One slice of the ground, from z = 0 to -PIECE.
function Tunnel.slice(n: number, column: number): Slice
	local m = Kit.model("Slice")
	local rng = Kit.random("slice" .. n)
	local soil: { Part } = {}
	Kit.block(m, C(0, -1, -PIECE / 2), V(column * 3 + 2, 2, PIECE), {
		color = rgb(74, 50, 42),
		material = M.Ground,
		shadow = false,
	})
	for i = 1, 3 do
		soil[i] = Kit.block(m, C((i - 2) * column, 0.8, -PIECE / 2), V(column - 0.3, 1.7, PIECE - 0.2), {
			color = Kit.shade(rgb(176, 118, 76), (n + i) % 2 * 0.07),
			material = M.Ground,
			shadow = false,
		})
	end
	for side = -1, 1, 2 do
		local x = side * column * 1.5
		Kit.block(m, C(x + side * 9, 2.4 + n % 2 * 0.5, -PIECE / 2), V(17, 9, PIECE), {
			color = Kit.shade(rgb(112, 74, 56), n % 3 * 0.04),
			material = M.Ground,
			shadow = false,
		})
		Kit.block(m, C(x + side * 26, 6 + n % 3, -PIECE / 2), V(18, 18, PIECE), {
			color = Kit.shade(rgb(84, 56, 46), n % 2 * 0.05),
			material = M.Slate,
			shadow = false,
		})
		local at = C(x + side * rng:NextNumber(3, 7), 6.9 + n % 2 * 0.5, -rng:NextNumber(2, 6))
		if (n + side) % 3 == 0 then
			Props.mushroom(m, at, 5, rgb(100, 220, 210), true)
		elseif (n + side) % 3 == 1 then
			Kit.block(m, at * C(0, 0.8, 0) * Angles(0.4, 0.5, 0.5), V(1.6, 4, 1.6), {
				color = if n % 2 == 0 then rgb(170, 120, 255) else rgb(90, 220, 255),
				material = M.Neon,
				shadow = false,
			})
		else
			Props.pebble(m, at, rng, 3.4, nil)
		end
	end
	return { model = m, soil = soil }
end

function Tunnel.thing(kind: string): Model
	local m = Kit.model(kind)
	if kind == "seed" then
		Kit.block(m, C(0, 0, 0), V(1.7, 2.2, 1.7), { color = rgb(255, 170, 60), shadow = false })
		Kit.block(m, C(0, 1.4, 0), V(1, 0.8, 1), { color = rgb(255, 232, 160), shadow = false })
	elseif kind == "gem" then
		Kit.block(m, Angles(0, 0, math.pi / 4), V(2.4, 2.4, 2.4), {
			color = rgb(80, 230, 255),
			material = M.Neon,
			shadow = false,
		})
		Kit.block(m, Angles(0, 0, math.pi / 4), V(3.1, 3.1, 3.1), {
			color = rgb(200, 250, 255),
			material = M.Glass,
			transparency = 0.6,
			shadow = false,
		})
	elseif kind == "rock" then
		Kit.block(m, C(0, 1.4, 0) * Angles(0.05, 0.25, 0.05), V(6, 4.4, 4.4), {
			color = rgb(134, 138, 156),
			material = M.Slate,
		})
		Kit.block(m, C(0.3, 3.8, 0) * Angles(0, -0.3, 0), V(3.8, 1.2, 2.8), {
			color = rgb(182, 186, 202),
			material = M.Slate,
			shadow = false,
		})
	else -- a worm that lies across, with a face
		for i = 0, 3 do
			Kit.block(m, C(i * 1.6 - 2.6, 1.2 + i % 2 * 0.7, 0), V(1.8, 2, 2), {
				color = if i % 2 == 0 then rgb(250, 130, 150) else rgb(236, 100, 126),
			})
		end
		for side = -1, 1, 2 do
			Kit.block(m, C(2.3 + side * 0.45, 2.5, 1.05), V(0.45, 0.6, 0.2), {
				color = rgb(24, 20, 26),
				shadow = false,
			})
		end
	end
	return m
end

-- The mole: a mountain of fur with a pink nose and digging hands. It looks towards -Z.
function Tunnel.mole(): Model
	local m = Kit.model("Mole")
	local FUR, PINK = rgb(96, 82, 106), rgb(255, 150, 170)
	Kit.block(m, C(0, 3.4, 3), V(9, 6.6, 9), { color = FUR })
	Kit.block(m, C(0, 3, -2.6), V(6.6, 5, 4), { color = Kit.shade(FUR, 0.1) })
	Kit.block(m, C(0, 2.6, -5), V(2.4, 2, 2), { color = PINK, shadow = false })
	Kit.block(m, C(0, 6.8, 3), V(5, 0.5, 6), { color = Kit.shade(FUR, 0.14), shadow = false })
	for side = -1, 1, 2 do
		Kit.block(m, C(side * 1.9, 5, -4.5), V(1.5, 1.7, 0.4), { color = rgb(255, 255, 255), shadow = false })
		Kit.block(m, C(side * 1.9, 5, -4.75), V(0.7, 1, 0.3), { color = rgb(24, 20, 26), shadow = false })
		Kit.block(m, C(side * 5, 1.6, -2.6) * Angles(0, side * 0.4, 0), V(3, 1.8, 4), { color = PINK })
		for claw = -1, 1 do
			Kit.block(m, C(side * 5 - side * 0.8 + claw, 1.6, -5.2), V(0.55, 0.8, 1.6), {
				color = rgb(255, 246, 222),
				shadow = false,
			})
		end
	end
	return m
end
return Tunnel
