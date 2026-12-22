--!strict
-- Small decorations: 14 parts at most, they are placed by the dozen.
local Kit = require(script.Parent.Parent.Kit)
local M = require(script.Parent.Parent.BuildingParts.Military)
local Soil = require(script.Parent.Parent.BuildingParts.Soil)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rgb, look, solid, tiny = Kit.rgb, M.look, M.solid, M.tiny
local B: { [string]: M.Builder } = {}

function B.clover(m)
	for i, p in { V(-1.2, 3.4, -0.8), V(1.4, 2.4, -1.2), V(0.5, 4.2, 1.2) } do
		local leaves = if i == 3 then 4 else 3 -- the tall one is lucky
		Kit.limb(m, V(p.X * 0.4, 0, p.Z * 0.4), p, 0.24, tiny(M.leafDark))
		Kit.ring(C(p) * A(0, i, 0), leaves, 0.75, function(_, cf)
			Kit.egg(m, cf * A(-0.25, 0, 0), V(1.35, 0.25, 1.5), if i == 3 then M.leaf else M.leafDark)
		end)
	end
end

function B.dirt_path(m, c)
	Kit.block(m, C(0, 0.04, 0), V(6, 0.12, 6), tiny(look(Soil.light, Enum.Material.Ground)))
	for i = 1, 6 do -- trodden pebbles
		local x, z =
			(i % 3 - 1) * 1.8 + c.rng:NextNumber(-0.5, 0.5), (i % 2) * 2.6 - 1.3 + c.rng:NextNumber(-0.7, 0.7)
		local s = c.rng:NextNumber(0.8, 1.5)
		Kit.egg(
			m,
			C(x, 0.08, z) * A(0, i, 0),
			V(s * 1.3, 0.24, s),
			tiny(if i % 2 == 0 then M.stone else look(Soil.mid, Enum.Material.Ground))
		)
	end
end

function B.grass_tuft(m, c)
	for i = 1, 9 do
		local a = i * 2.4
		local lean = 0.6 + i % 3 * 0.75
		local root = V(math.sin(a) * 0.7, -0.5, math.cos(a) * 0.7)
		local tip =
			V(math.sin(a) * lean * 1.25, c.rng:NextNumber(4, 6.6) - lean * 0.7, math.cos(a) * lean * 1.25)
		M.spike(m, root, tip, 0.85, if i % 2 == 0 then M.leaf else M.leafDark, 0.3)
	end
	for i, p in { V(1.5, 1.9, -1.5), V(-1.7, 2.3, -0.9), V(0.3, 1.4, -2) } do -- buds
		local petal = ({ rgb(255, 214, 80), rgb(250, 150, 190), rgb(252, 250, 244) })[i]
		Kit.egg(m, C(p) * A(-0.4, 0, 0), V(1.1, 0.8, 1.1), tiny(look(petal)))
	end
end

function B.toadstool(m)
	local red = look(rgb(222, 52, 44), nil, { reflectance = 0.05 })
	Kit.cylinder(m, C(0, 2.7, 0), 5.4, 1.9, solid(M.bone))
	Kit.egg(m, C(0, 0.6, 0), V(3.2, 3, 3.2), M.bone)
	Kit.cylinder(m, C(0, 4.6, 0), 0.4, 3, tiny(M.silk))
	Kit.cylinder(m, C(0, 5.7, 0), 0.5, 7.2, M.bone)
	Kit.egg(m, C(0, 6, 0), V(8, 5, 8), red)
	Kit.ring(C(0, 7.25, 0) * A(0, 0.3, 0), 5, 3.4, function(i, cf)
		Kit.egg(m, cf * A(math.rad(-45), 0, 0), V(1.7 - i % 2 * 0.4, 0.5, 1.5 - i % 2 * 0.4), tiny(M.silk))
	end)
	Kit.egg(m, C(0.2, 8.45, 0), V(1.8, 0.4, 1.8), tiny(M.silk))
	Kit.limb(m, V(1.6, 0, -1.8), V(2.4, 2.2, -2.4), 0.8, tiny(M.bone)) -- little sibling
	Kit.egg(m, C(2.4, 2.4, -2.4), V(2.6, 1.8, 2.6), red)
end

function B.pebble_lamp(m, c)
	local glow = rgb(255, 214, 120)
	Kit.egg(m, C(0, 0.3, 0), V(5, 1.8, 5), M.stoneDark)
	Kit.egg(m, C(0, 1.4, 0), V(3.4, 1.6, 3.2), M.stone)
	Kit.cylinder(m, C(0, 2.1, 0), 0.4, 2.3, tiny(look(c.colony)))
	Kit.light(Kit.egg(m, C(0, 3.4, 0), V(2.6, 2.8, 2.6), M.glow(glow)), glow, 16, 1)
	Kit.egg(m, C(0, 4.8, 0), V(2.4, 0.9, 2.4), M.stone)
	Kit.egg(m, C(1.9, 0.5, -1.6), V(1.2, 1, 1.1), tiny(M.stone))
	Kit.egg(m, C(-0.5, 5.2, 0.2) * A(0, 0, 0.12), V(1.7, 0.5, 1.6), tiny(M.leaf)) -- moss
	Kit.egg(m, C(-1.7, 0.9, 0.9), V(1.9, 1, 1.9), tiny(M.leafDark))
	Kit.cylinder(m, C(-1.7, 0.7, -1.7), 1.4, 0.45, tiny(M.bone)) -- a toadstool keeping warm
	Kit.egg(m, C(-1.7, 1.5, -1.7), V(1.5, 0.9, 1.5), tiny(look(rgb(232, 84, 66))))
end

function B.daisy(m)
	local centre = C(0, 11, -0.4) * A(math.rad(52), 0, 0)
	Kit.limb(m, V(0.5, 0, 0.6), V(0, 5.6, 1), 0.6, solid(M.leafDark))
	Kit.limb(m, V(0, 5.4, 1), V(0, 11, -0.2), 0.55, M.leafDark)
	Kit.ring(centre * A(-math.pi / 2, 0, 0), 9, 2.7, function(_, cf)
		Kit.egg(m, cf, V(1.8, 0.35, 3.8), M.look(rgb(252, 250, 244)))
	end)
	Kit.egg(m, centre, V(3, 3, 1.5), look(rgb(250, 196, 40)))
	M.leafBlade(m, V(0.3, 1, 0.6), V(-3.6, 3.4, 0.6), 2, M.leaf)
	M.leafBlade(m, V(0.2, 2.4, 0.8), V(3.6, 5.2, 1.4), 1.8, M.leaf)
end

function B.bottle_cap(m, c)
	Kit.cylinder(m, C(0, 0.4, 0), 0.8, 16.6, solid(look(c.colony, Enum.Material.Metal)))
	Kit.cylinder(m, C(0, 0.7, 0), 0.5, 13, tiny(M.bone))
	Kit.cylinder(m, C(0, 0.8, 0), 0.5, 11.6, tiny(look(c.colony, Enum.Material.Metal)))
	Kit.ring(C(0, 1.05, 0), 5, 5.2, function(_, cf) -- star pressed into the middle
		M.spike(m, (cf * C(0, 0, 6.4)).Position, cf.Position, 2.6, tiny(M.bone), 0.4)
	end)
	for i = 0, 5 do -- crimped rim, two teeth to a bar
		Kit.block(m, C(0, 0.3, 0) * A(0, i * math.pi / 6, 0), V(17.6, 0.5 + i * 0.01, 2.4), tiny(M.metal))
	end
end

function B.snail_shell(m)
	local shell, line = look(rgb(222, 164, 104), nil, { reflectance = 0.06 }), look(rgb(146, 88, 58))
	local cream = look(rgb(248, 226, 190))
	local axis = C(0, 4.4, 0.8) * A(0, math.pi / 2, 0)
	Kit.egg(m, axis, V(9, 9, 5.4), solid(shell))
	for _, s in { -1, 1 } do -- coil drawn as nested whorls
		M.disc(m, axis * C(0.3, 0.2, s * 2), 6.8, 0.9, tiny(line))
		Kit.egg(m, axis * C(0.3, 0.2, s * 1.9), V(6.2, 6.2, 2.6), cream)
		M.disc(m, axis * C(0.6, 0.4, s * 3), 3.6, 0.5, tiny(line))
		Kit.egg(m, axis * C(0.6, 0.4, s * 2.9), V(3.1, 3.1, 2), shell)
	end
	Kit.egg(m, C(0, 2.2, -2.4) * A(-0.5, 0, 0), V(5.6, 4.6, 6), shell)
	Kit.egg(m, C(0, 1.7, -4.3) * A(-0.35, 0, 0), V(5, 4, 1.8), cream)
	Kit.egg(m, C(0, 1.5, -4.8) * A(-0.35, 0, 0), V(3.8, 3, 1.4), tiny(M.hole))
	Kit.egg(m, C(0, 0, 0.6), V(8, 0.8, 8), tiny(M.leafDark))
end

function B.lost_marble(m)
	Kit.egg(m, C(0, 0, 0), V(11, 1.6, 11), look(Soil.mid, Enum.Material.Ground))
	Kit.ball(
		m,
		C(0, 5, 0),
		9,
		look(
			rgb(170, 215, 245),
			Enum.Material.Glass,
			{ transparency = 0.55, reflectance = 0.2, collide = true }
		)
	)
	for i, col in { rgb(255, 90, 160), rgb(90, 120, 255), rgb(80, 230, 220) } do -- swirl
		local cf = C(0, 5, 0) * A(0.5, i * 1.05, 0.4)
		Kit.egg(m, cf, V(2, 7.6, 0.6), M.glow(col, "Spin"))
	end
	for i, p in { V(1.6, 6.8, -1.8), V(-2, 4, -2), V(-1.4, 7.4, 1.2), V(2.4, 3.6, 1.4) } do -- stars
		Kit.ball(m, C(p), 0.35 + i % 2 * 0.2, M.glow(rgb(255, 250, 220)))
	end
	Kit.egg(
		m,
		C(-1.9, 7.4, -3) * A(0.6, 0.5, 0.4),
		V(1.9, 1.1, 0.4),
		tiny(look(rgb(255, 255, 255), nil, { transparency = 0.2 }))
	)
end

function B.queen_statue(m, c)
	local marble = look(rgb(226, 222, 212), Enum.Material.Marble)
	Kit.cylinder(m, C(0, 1, 0), 2, 15, solid(M.stoneDark))
	Kit.cylinder(m, C(0, 3.6, 0), 3.4, 10, solid(M.stone))
	Kit.cylinder(m, C(0, 3.6, 0), 1.2, 10.4, tiny(look(c.colony)))
	Kit.egg(m, C(0, 8.6, 1.4) * A(0.35, 0, 0), V(6.4, 8.6, 6.8), marble)
	Kit.egg(m, C(0, 14, -0.4) * A(-0.12, 0, 0), V(4, 5.6, 4), marble)
	Kit.egg(m, C(0, 18.2, -1.2), V(4.8, 3.8, 4), marble)
	Kit.cylinder(m, C(0, 20, -1), 0.9, 3.4, tiny(M.gold))
	for i = -1, 1 do -- crown points
		M.spike(m, V(i * 1.1, 19.8, -1.2), V(i * 1.7, 22.2 - math.abs(i) * 0.5, -1.2), 1.1, tiny(M.gold))
	end
	for _, x in { -1, 1 } do
		M.spike(m, V(x * 0.9, 18.4, -2.2), V(x * 4.2, 21.6, -5.4), 0.8, marble)
		M.leafBlade(m, V(x * 0.6, 14.8, 1), V(x * 8.4, 15.4, 5.4), 4.4, marble, V(0, 1, -0.7))
	end
end

return B
