--!strict
-- Under the ground for Tunnel Dash: a wide seam of soft earth between hard banks, below a roof that is cut open so that the
-- player can look in. The way leads towards -Z, away from the camera. The client carves the soft earth (`Slice.soil`).
local Kit = require(script.Parent.Parent.Kit)
local Props = require(script.Parent.Parent.World.Props)
local V, C, rgb = Vector3.new, CFrame.new, Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material

local PIECE = 12 -- studs of the way in one slice
local TOP = 3.6 -- of the soft earth; the floor of a tunnel is at 0
local BANK, CUT = 4.4, 14.5 -- tops of the hard banks beside it and of the cut roof over those
local WIDE = 130 -- half of all there is

export type Layer = {
	to: number, -- studs of the way at which the next one begins
	soil: Color3, -- soft earth
	bank: Color3,
	roof: Color3,
	floor: Color3, -- of a dug tunnel
	low: { string }, -- what stands on the banks
	high: { string }, -- what sticks in the cut roof
}
export type Slice = {
	model: Model,
	soil: { { Part } }, -- by column: what is left of it before and after the piece that has been dug
	clods: { { part: Part, column: number, z: number } }, -- lumps on top, gone once the earth under them is
	loose: { { part: Part, column: number, z: number, cf: CFrame } }, -- crumbled earth, for the floor of a dug tunnel
	painted: { { part: Part, of: string, shade: number } },
}

local LAYERS: { Layer } = {
	{
		to = 168,
		soil = rgb(172, 118, 76),
		bank = rgb(122, 82, 56),
		roof = rgb(70, 47, 36),
		floor = rgb(66, 44, 34),
		low = { "root", "root", "stone" },
		high = { "vein", "vein", "stone" },
	},
	{
		to = 444,
		soil = rgb(214, 124, 74),
		bank = rgb(160, 82, 52),
		roof = rgb(88, 45, 33),
		floor = rgb(86, 44, 34),
		low = { "stone", "root", "bone" },
		high = { "stone", "shell", "stone" },
	},
	{
		to = 804,
		soil = rgb(206, 160, 98),
		bank = rgb(176, 130, 78),
		roof = rgb(94, 67, 44),
		floor = rgb(92, 65, 44),
		low = { "bone", "stone", "crystal" },
		high = { "shell", "ribs", "bone" },
	},
	{
		to = 1224,
		soil = rgb(166, 104, 132),
		bank = rgb(116, 70, 98),
		roof = rgb(64, 38, 58),
		floor = rgb(60, 36, 54),
		low = { "crystal", "mushroom", "crystal" },
		high = { "crystal", "stone", "ribs" },
	},
	{
		to = math.huge,
		soil = rgb(120, 102, 176),
		bank = rgb(80, 68, 130),
		roof = rgb(46, 39, 82),
		floor = rgb(42, 35, 70),
		low = { "mushroom", "crystal", "mushroom" },
		high = { "crystal", "mushroom", "shell" },
	},
}
local Tunnel = { PIECE = PIECE, TOP = TOP, BANK = BANK, CUT = CUT, LAYERS = LAYERS }

function Tunnel.layer(depth: number): Layer
	for _, layer in LAYERS do
		if depth < layer.to then
			return layer
		end
	end
	return LAYERS[#LAYERS]
end

-- One slice, from z = 0 to -PIECE; `n` makes each a little different. Its colours come with `paint`.
function Tunnel.slice(n: number, column: number): Slice
	local m = Kit.model("Slice")
	local rng = Kit.random("slice" .. n)
	local slice: Slice = { model = m, soil = {}, clods = {}, loose = {}, painted = {} }
	local function earth(of: string, shade: number, cf: CFrame, size: Vector3): Part
		local part = Kit.block(m, cf, size, { material = M.Ground, shadow = false })
		table.insert(slice.painted, { part = part, of = of, shade = shade })
		return part
	end
	earth("floor", 0, C(0, -1, -PIECE / 2), V(column * 3 + 2, 2, PIECE))
	for c = 1, 3 do
		local x, shade = (c - 2) * column, if c == 2 then 0.05 else 0
		slice.soil[c] = {
			earth("soil", shade, C(x, TOP / 2, -PIECE / 2), V(column, TOP, PIECE)),
			earth("soil", shade, C(x, -4, -PIECE / 2), V(column, TOP, 1)),
		}
		local z = -rng:NextNumber(1.5, PIECE - 1.5)
		local lean = Angles(rng:NextNumber(0.2, 0.5), rng:NextNumber(0, 6), rng:NextNumber(-0.4, 0.4))
		local clod = earth(
			"soil",
			if rng:NextNumber() < 0.5 then 0.1 else -0.12,
			C(x + rng:NextNumber(-2, 2), TOP - 0.2, z) * lean,
			V(rng:NextNumber(1.3, 2.4), 1.2, rng:NextNumber(1.1, 1.9))
		)
		table.insert(slice.clods, { part = clod, column = c, z = -z })
		for side = -1, 1, 2 do -- what she kicked aside lies along the foot of both walls
			local tall = rng:NextNumber(0.9, 2.3)
			local far = -rng:NextNumber(1, 5) - (side + 1) * PIECE / 4
			local cf = C(x + side * (column / 2 - 0.5), tall / 2 - 0.2, far)
				* Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(-0.7, 0.7), side * 0.25)
			local lying =
				earth("soil", -rng:NextNumber(0.16, 0.36), cf, V(1.7, tall, rng:NextNumber(1.8, 3.2)))
			table.insert(slice.loose, { part = lying, column = c, z = -far, cf = cf })
		end
	end
	for side = -1, 1, 2 do
		local edge = column * 1.5
		earth(
			"bank",
			rng:NextNumber(-0.08, 0.04),
			C(side * (edge + 9), BANK / 2 - 1, -PIECE / 2),
			V(18, BANK + 2, PIECE)
		)
		local lip = edge + rng:NextNumber(1.6, 3.6)
		-- the cut is one flat face, and darker the further from her light
		earth(
			"roof",
			rng:NextNumber(-0.05, 0.03),
			C(side * (lip + WIDE) / 2, CUT - 2, -PIECE / 2),
			V(WIDE - lip, 4, PIECE)
		)
		local step = edge + rng:NextNumber(17, 21)
		earth("roof", -0.42, C(side * (step + WIDE) / 2, CUT + 1, -PIECE / 2), V(WIDE - step, 3, PIECE))
		-- a piece of the roof that hangs in
		earth(
			"roof",
			rng:NextNumber(0.02, 0.14),
			C(side * (lip - 0.2), CUT - 2.4 - rng:NextNumber(0, 1), -rng:NextNumber(3, PIECE - 3))
				* Angles(0, rng:NextNumber(-0.5, 0.5), side * 0.2),
			V(3.4, 3.4, rng:NextNumber(3, 6))
		)
	end
	return slice
end

function Tunnel.paint(slice: Slice, layer: Layer)
	for _, p in slice.painted do
		p.part.Color = Kit.shade((layer :: any)[p.of], p.shade)
	end
end

-- What she is about to bite off: lumps that stick out of the wall of earth, whose foot is at the pivot. `Tunnel.bite`
-- lays them anew. It faces +Z, where she comes from.
function Tunnel.face(): { Part }
	local m = Kit.model("Face")
	local lumps: { Part } = {}
	for i = 1, 8 do
		lumps[i] = Kit.block(m, C(), V(2.3, 2, 2), { material = M.Ground, shadow = false })
	end
	return lumps
end
function Tunnel.bite(lumps: { Part }, at: CFrame, count: number, soil: Color3)
	for i, lump in lumps do
		local a = (i * 0.618 + count * 0.381) % 1
		local b = (i * 0.414 + count * 0.732) % 1
		lump.CFrame = at
			* C((i - 1) % 4 * 2 - 3 + (b - 0.5) * 0.7, if i <= 4 then 0.9 else 2.7, a * 0.7 - 0.5)
			* Angles(b * 0.5 - 0.25, a - 0.5, b * 0.7 - 0.35)
		lump.Color = Kit.shade(soil, a * 0.34 - 0.24)
	end
end

local BONE, ROOT = rgb(240, 228, 200), rgb(188, 146, 104)
local GLOW = { rgb(170, 120, 255), rgb(90, 220, 255) }
-- Buried things, that lie at the pivot. `side` is +1 to the right of the way: roots come out of the wall there.
function Tunnel.find(kind: string, side: number): Model
	local m = Kit.model(kind)
	local rng = Kit.random(kind .. side)
	local function bone(cf: CFrame, size: Vector3, shade: number?)
		Kit.block(m, cf, size, { color = Kit.shade(BONE, shade or 0), shadow = false })
	end
	if kind == "root" then -- hangs from the roof and feels its way down the bank
		local last = V(side * 3.5, 9, 0)
		for i, to in
			{
				V(side * -0.4, 7.4, 1.4),
				V(side * -1.6, 4, -0.6),
				V(side * -0.6, 1.4, 1.2),
				V(side * -2.2, 0.1, 2.6),
			}
		do
			Props.bar(m, last, to, 1.5 - i * 0.26, { color = Kit.shade(ROOT, -i * 0.07), shadow = false })
			last = to
		end
		Props.bar(m, V(side * -1.6, 4, -0.6), V(side * -3, 1.6, -2.4), 0.45, { color = ROOT, shadow = false })
	elseif kind == "vein" then -- a root that the cut has laid bare
		local last = V(side * 9, 0.2, 1)
		for i, to in { V(side * 4, 0.3, -1.6), V(0, 0.2, 0.6), V(side * -4, 0, -1.4) } do
			Props.bar(m, last, to, 1.9 - i * 0.4, { color = Kit.shade(ROOT, -i * 0.06), shadow = false })
			last = to
		end
		Props.bar(m, V(0, 0.2, 0.6), V(side * -2.4, 0.1, 4), 0.6, { color = ROOT, shadow = false })
		Props.bar(m, V(side * 4, 0.3, -1.6), V(side * 1.6, 0.1, -5), 0.7, { color = ROOT, shadow = false })
	elseif kind == "stone" then
		Props.pebble(m, C(0, 0, 0), rng, 4.4, nil)
		Props.pebble(m, C(side * 2.4, 0, 2), rng, 2.4, nil)
	elseif kind == "bone" then
		local lie = C(0, 0.5, 0) * Angles(0, 0.6 * side, 0.1)
		bone(lie, V(5, 0.8, 0.8))
		bone(lie * C(-2.7, 0, 0), V(1.1, 1.05, 2), 0.2)
		bone(lie * C(2.7, 0, 0.1), V(1.2, 1.1, 1.8), 0.14)
	elseif kind == "ribs" then -- of something long that sank here
		bone(C(0, 0.4, 0), V(0.9, 0.9, 8.4), -0.06)
		for i = 0, 3 do
			local long = 5.6 - math.abs(i - 1.2) * 0.9
			bone(C(0, 0.35, i * 2 - 3) * Angles(0, 0.12, 0), V(long, 0.6, 0.65), 0.1)
		end
		bone(C(0, 0.6, -5.6), V(2.8, 1.2, 2.6), 0.15)
		for eye = -1, 1, 2 do
			Kit.block(
				m,
				C(eye * 0.7, 1.15, -5.8),
				V(0.7, 0.3, 0.8),
				{ color = rgb(40, 28, 32), shadow = false }
			)
		end
	elseif kind == "shell" then -- a snail turned to stone
		local at = V(0, 0.3, 0)
		for i = 0, 7 do
			local a, r = i * 0.95, 0.5 + i * 0.36
			bone(
				C(at + V(math.cos(a) * r, 0, math.sin(a) * r)) * Angles(0, -a, 0),
				V(0.7 + i * 0.13, 0.8, 0.9 + i * 0.3),
				if i % 2 == 0 then -0.2 else 0.05
			)
		end
	elseif kind == "crystal" then
		local color = GLOW[(side + 3) // 2]
		for i, tall in { 5, 3.4, 2.6 } do
			Kit.block(
				m,
				C((i - 1) * (if i == 2 then 1.4 else -0.8), tall * 0.36, (i - 2) * 1.2)
					* Angles((i - 2) * 0.4, 0.6 * i, (2 - i) * 0.35),
				V(1.5 - i * 0.2, tall, 1.5 - i * 0.2),
				{ color = Kit.shade(color, i * 0.12 - 0.12), material = M.Neon, shadow = false }
			)
		end
	else
		for i, tall in { 5, 2.8 } do
			local foot = C(if i == 1 then 0 else side * -2.4, 0, i * 1.6 - 1.6)
			Kit.block(
				m,
				foot * C(0, tall * 0.35, 0),
				V(0.24, 0.7, 0.24) * tall,
				{ color = rgb(232, 224, 210), shadow = false }
			)
			for step, wide in { 0.9, 0.56 } do
				Kit.block(m, foot * C(0, tall * (0.62 + step * 0.17), 0), V(wide, 0.18, wide) * tall, {
					color = Kit.shade(rgb(60, 226, 200), step * 0.14 - 0.14),
					material = M.Neon,
					shadow = false,
				})
			end
		end
	end
	return m
end

-- What lies in the columns; the pivot is on top of the soft earth, or on the floor for a rock and what is left of it.
function Tunnel.thing(kind: string): Model
	local m = Kit.model(kind)
	if kind == "seed" then
		Kit.block(m, C(0, 0, 0), V(1.7, 2.2, 1.7), { color = rgb(255, 200, 40), shadow = false })
		Kit.block(m, C(0, 1.4, 0), V(1, 0.8, 1), { color = rgb(255, 244, 190), shadow = false })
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
		Kit.block(m, C(0, 2.9, 0) * Angles(0.05, 0.25, 0.05), V(6, 6, 4.4), {
			color = rgb(150, 154, 172),
			material = M.Slate,
		})
		Kit.block(m, C(0.3, 6.1, 0) * Angles(0, -0.3, 0), V(3.8, 1.2, 2.8), {
			color = rgb(206, 210, 224),
			material = M.Slate,
			shadow = false,
		})
	elseif kind == "rubble" then
		for i, p in
			{ V(-2.7, 0.7, -0.6), V(2.6, 0.8, 0.8), V(-1.2, 0.4, 1.6), V(1.3, 0.3, -1.4), V(0.2, 0.2, 0.2) }
		do
			Kit.block(m, C(p) * Angles(i, i * 2, 0.3), V(2.4, 1.7, 2) * (1.1 - i * 0.13), {
				color = Kit.shade(rgb(150, 154, 172), i % 2 * 0.2),
				material = M.Slate,
				shadow = false,
			})
		end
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
