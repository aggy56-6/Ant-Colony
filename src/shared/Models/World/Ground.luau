--!strict
-- Lawn, soil paths and the six plot beds. Everything flat collides, so feet stand on what is seen; the steps between
-- layers are too low to notice. Heights are in Layers. (No invisible floor: the default camera passes through those.)
local Territories = require(script.Parent.Parent.Parent.Config.Territories)
local Game = require(script.Parent.Parent.Parent.Config.Game)
local Kit = require(script.Parent.Parent.Kit)
local Layers = require(script.Parent.Layers)
local Layout = require(script.Parent.Layout)
local Props = require(script.Parent.Props)
local V, C = Vector3.new, CFrame.new
local rgb = Kit.rgb
local M = Enum.Material

local Ground = {}
local LAWN = rgb(122, 178, 72)
local STRIPE = rgb(132, 189, 78)
local FAR = rgb(96, 146, 66)
local VERGE = rgb(146, 158, 82)
local PATH = rgb(196, 152, 104)
local PATCHES = { rgb(114, 170, 68), rgb(142, 196, 84), rgb(136, 182, 74) }

function Ground.lawn(model: Model, rng: Random)
	local size = 2048
	Kit.block(
		model,
		C(0, Layers.UNDERLAY - 8, 0),
		V(size, 16, size),
		{ color = LAWN, material = M.Grass, collide = true, shadow = false }
	)
	for x = -1, 1 do
		for z = -1, 1 do
			if x ~= 0 or z ~= 0 then
				Kit.block(
					model,
					C(x * size, Layers.FAR - 8, z * size),
					V(size, 16, size),
					{ color = FAR, material = M.Grass, shadow = false }
				)
			end
		end
	end
	-- mown strips, side by side
	local width = Layout.YARD * 2 / 13
	for i = 1, 13 do
		Kit.block(model, C(-Layout.YARD + (i - 0.5) * width, Layers.LAWN - 0.5, 0), V(width, 1, size), {
			color = if i % 2 == 1 then STRIPE else LAWN,
			material = M.Grass,
			collide = true,
			shadow = false,
		})
	end
	-- darker and lighter turf in stepped, square-cornered patches; no two overlap
	local taken: { { at: Vector3, reach: number } } = {}
	for _ = 1, 34 do
		local r = Layout.YARD - 90
		local size = rng:NextNumber(50, 120)
		local at: Vector3
		local free = false
		while not free do
			at = V(rng:NextNumber(-r, r), 0, rng:NextNumber(-r, r))
			free = true
			for _, other in taken do
				local d = at - other.at
				if math.max(math.abs(d.X), math.abs(d.Z)) < (size + other.reach) * 0.56 then
					free = false
					break
				end
			end
		end
		table.insert(taken, { at = at, reach = size })
		local look =
			{ color = Props.pick(rng, PATCHES), studs = "top" :: "top", collide = true, shadow = false }
		local spot = C(at) * C(0, Layers.TURF - 0.5, 0)
		Kit.block(model, spot, V(size, 1, size * 0.62), look)
		Kit.block(model, spot * C(size * 0.08, 0, size * 0.04), V(size * 0.56, 1, size), look)
	end
end

local RIM = 6.6 -- studs of soil around a plot's bed

-- Trims a lane so it stops just inside the territory rings at its ends, or at the edge of a plot's soil.
local function visible(lane: Layout.Lane): (Vector3, Vector3)
	local a, b = lane.a, lane.b
	local dir = (b - a).Unit
	if Layout.inPlot(a, 1) then
		a += dir * RIM
	end
	for _, def in Territories.list do
		if def.kind ~= "Home" then
			if (def.position - lane.a).Magnitude < 1 then
				a += dir * (def.radius - 4)
			elseif (def.position - lane.b).Magnitude < 1 then
				b -= dir * (def.radius - 4)
			end
		end
	end
	return a, b
end

function Ground.lanes(model: Model, rng: Random)
	for index, lane in Layout.lanes do
		if not lane.drawn then
			continue
		end
		local a, b = visible(lane)
		local length = (b - a).Magnitude
		local frame = CFrame.lookAt((a + b) / 2, b)
		local function strip(width: number, y: number, color: Color3, short: number)
			Kit.block(
				model,
				frame * C(0, y - 0.5, 0),
				V(width, 1, length - short),
				{ color = color, material = M.Ground, collide = true, shadow = false }
			)
		end
		strip(lane.width + 3, Layers.VERGE, VERGE, 0)
		strip(lane.width - 3, Layers.PATH + 0.005 + index % 2 * 0.01, PATH, 1)
		-- overlapping slabs of soil break the ruler-straight edge
		local steps = math.max(2, math.round(length / 34))
		for i = 1, steps do
			local along = ((i - 0.5) / steps - 0.5) * length
			local side = if i % 2 == 0 then 1 else -1
			local spot = frame * C(side * rng:NextNumber(1, 2.6), 0, along)
			local turn = rng:NextNumber(-0.16, 0.16)
			turn += math.sign(turn) * 0.06 -- never quite in line with the edge it crosses
			Kit.block(
				model,
				spot * C(0, Layers.PATH - 0.5, 0) * CFrame.Angles(0, turn, 0),
				V(lane.width * rng:NextNumber(0.9, 1.06), 1, rng:NextNumber(9, 19)),
				{ color = PATH, material = M.Ground, collide = true, shadow = false }
			)
			if lane.width > 12 and i % 2 == 1 then
				local rim = frame * C(-side * (lane.width / 2 + rng:NextNumber(1.5, 3)), 0, along)
				Props.pebble(model, rim, rng, rng:NextNumber(2, 4))
			end
		end
	end
end

local STOREYS = { 82, 70, 58, 46, 34, 24 } -- widths of the mound's storeys from the ground up
local STOREY = 5.6

-- What an avatar bumps into and can climb: an unseen block or two for each storey and one for the porch. Kept apart from
-- the mound itself, so that yards saved before there was any get them at boot.
function Ground.solid(model: Model)
	local function block(cf: CFrame, size: Vector3)
		-- pointers look through it, as through everything unseen
		Kit.block(model, cf, size, { transparency = 1, collide = true, shadow = false }).CanQuery = false
	end
	for slot = 1, Game.MAX_PLAYERS do
		local mound = Layout.mound(slot)
		for i, w in STOREYS do
			-- down to the ground, so nobody ends up between two of them
			local top = i * STOREY
			local at = mound * C(0, top / 2, 0)
			if i <= 3 then
				block(at, V(w, top, w * 0.7))
				block(at, V(w * 0.7, top, w))
			else -- small enough up there
				block(at, V(w * 0.86, top, w * 0.86))
			end
		end
		block(mound * C(0, 8.25, -37.2), V(20, 16.5, 14.4))
	end
end

-- The mound: storeys of packed soil with a doorway, lit windows, planted ledges and a crater on top.
function Ground.mound(model: Model, fine: Instance, mound: CFrame, rng: Random)
	local soil = rgb(172, 126, 84)
	for i, w in STOREYS do
		Props.tier(model, mound * C(0, (i - 1) * STOREY - 0.5, 0), 6.1, w, {
			color = Kit.shade(soil, (i - 1) * 0.05 - i % 2 * 0.05),
			studs = if i % 2 == 0 then "all" else "top",
		})
	end
	Kit.block(model, mound * C(0, 33.45, 0), V(15, 0.6, 15), { color = rgb(70, 46, 34), shadow = false })
	-- doorway: timber frame, dark inside, a step
	Kit.block(
		model,
		mound * C(0, 8, -36.8),
		V(23, 17, 12),
		{ color = Kit.shade(soil, 0.12), material = M.Ground }
	)
	Kit.block(model, mound * C(0, 6.6, -43.6), V(13, 13, 1.8), { color = rgb(60, 38, 30), shadow = false })
	for _, x in { -1, 1 } do
		Kit.block(
			model,
			mound * C(x * 7.6, 7, -44.6),
			V(2.6, 14, 2.6),
			{ color = Props.BARK, material = M.Wood }
		)
	end
	Kit.block(
		model,
		mound * C(0, 14.4, -44.8),
		V(20, 2.8, 3.2),
		{ color = Kit.shade(Props.BARK, 0.14), material = M.Wood }
	)
	Kit.block(model, mound * C(0, 0.4, -48), V(16, 1, 7), { color = Props.STONE[1], studs = "top" })
	-- windows sit on the storeys' front faces
	for _, w in { { -14, 2, 0 }, { 14, 2, 0 }, { 0, 4, 0 }, { -8, 5, 0 }, { 8, 5, 0 } } do
		local storey = w[2]
		local width = STOREYS[storey]
		local near = if math.abs(w[1]) < width * 0.35 then width / 2 else width * 0.35
		local pane = mound * C(w[1], (storey - 1) * STOREY + 2.8, -near)
		local size = if storey == 5 then 3 else 4.4
		Kit.block(
			model,
			pane,
			V(size + 1.8, size + 0.8, 1.6),
			{ color = rgb(120, 82, 56), material = M.Wood }
		)
		Kit.block(model, pane, V(size, size - 0.6, 2.2), {
			color = rgb(255, 208, 120),
			material = M.Neon,
			shadow = false,
		})
	end
	for i, ledge in
		{
			{ 30, 12, 20.4 },
			{ -29.4, 12, 16 },
			{ 20, 17.6, -14 },
			{ -21, 23, 0 },
			{ 6, 23.2, 18 },
			{ -33, 6.4, -12 },
		}
	do
		local at = mound * C(ledge[1], ledge[2] - 0.8, ledge[3])
		Kit.block(fine, at, V(12, 1.6, 9), {
			color = Props.GRASS[i % 4 + 1],
			material = M.Grass,
			shadow = false,
		})
		if i % 2 == 1 then
			Props.bloom(fine, at, 7, Props.PETALS[i % #Props.PETALS + 1])
		else
			Props.grass(fine, at, rng, 8, 3)
		end
	end
	-- winter stores: split logs one side, a crate of seeds the other
	for i, p in { { 0, 2 }, { 5, 2 }, { 10, 2 }, { 2.5, 6 }, { 7.5, 6 } } do
		local log = mound * C(-58 + p[1], p[2] - 0.1, -20)
		Kit.block(model, log, V(4.4, 4, 18), { color = Kit.shade(Props.BARK, i * 0.05), material = M.Wood })
		if i % 2 == 0 then
			Kit.block(fine, log, V(3, 2.6, 18.5), { color = rgb(230, 194, 144), shadow = false })
		end
	end
	local crate = mound * C(52, Layers.LAWN, -22) * CFrame.Angles(0, -0.3, 0)
	Kit.block(model, crate * C(0, 4, 0), V(12, 8, 11), { color = rgb(206, 154, 98), studs = "inlet" })
	for i, p in { V(-3, 8.4, 2), V(3, 8.2, 1), V(0, 8.8, -3) } do
		Kit.block(fine, crate * C(p) * CFrame.Angles(0, i, 0.2), V(4, 3, 4), {
			color = Props.PETALS[i + 1],
			shadow = false,
		})
	end
	Kit.ring(mound, 5, 47.5, function(i, spot)
		if i > 1 then -- the first would stand in the doorway
			Props.pebble(model, spot, rng, rng:NextNumber(5.5, 8.6))
		end
	end)
end

function Ground.plot(model: Model, slot: number, rng: Random)
	local plot = Territories.plotCFrame(slot)
	local half = Layout.PLOT_HALF
	Kit.block(
		model,
		plot * C(0, Layers.RIM - 0.5, 0),
		V(half * 2 + RIM * 2, 1, half * 2 + RIM * 2),
		{ color = rgb(120, 86, 58), material = M.Ground, collide = true, shadow = false }
	)
	Kit.block(
		model,
		plot * C(0, Layers.BED - 0.5, 0),
		V(half * 2, 1, half * 2),
		{ color = rgb(140, 102, 70), studs = "top", collide = true, shadow = false, name = "Bed" }
	)
	-- unowned soil is broken into turned squares; all of it lies flat, under the owned land and the placing grid
	local cells = 4
	local cell = half * 2 / cells
	for x = 1, cells do
		for z = 1, cells do
			if (x + z) % 2 == 0 then
				local clod = plot
					* C(
						(x - 0.5) * cell - half + rng:NextNumber(-3, 3),
						Layers.CLOD - 0.5,
						(z - 0.5) * cell - half + rng:NextNumber(-3, 3)
					)
				local size = rng:NextNumber(0.5, 0.78) * cell
				local look = {
					color = if rng:NextNumber() < 0.4 then rgb(156, 116, 80) else rgb(128, 92, 63),
					studs = "inlet" :: "inlet",
					collide = true,
					shadow = false,
				}
				Kit.block(model, clod, V(size, 1, size * 0.6), look)
				Kit.block(model, clod, V(size * 0.55, 1, size), look)
			end
		end
	end
	-- border: squared timbers laid end to end with a gap for the gate, stones at the joints
	local fine = Props.fine(model)
	local rim = half + 3.5
	for side = 0, 3 do
		local edge = plot * CFrame.Angles(0, side * math.pi / 2, 0)
		local from = -rim
		while from < rim - 1 do
			local to = from + 43.6
			if to > rim - 12 then -- no stub buried in the corner stone
				to = rim
			end
			if side == 0 and from > -60 and from < 0 then
				to = -16.65 -- up to the gate post
			end
			local y = 1.6 + rng:NextNumber(-0.3, 0.3)
			if not (side == 0 and from >= -17 and from < 16) then
				local za, zb = rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)
				local a, b = edge * V(from + 1, y, -rim + za), edge * V(to - 1, y, -rim + zb)
				local thick = rng:NextNumber(2.8, 3.6)
				local bark = Kit.shade(Props.BARK, rng:NextNumber(0, 0.25))
				Props.bar(model, a, b, thick, { color = bark, material = M.Wood })
				local out = edge * C((from + to) / 2, 0, -rim)
				if rng:NextNumber() < 0.6 then -- moss on the timber
					Kit.block(
						fine,
						out * C(rng:NextNumber(-6, 6), y + thick / 2, (za + zb) / 2),
						V(rng:NextNumber(5, 11), 0.9, thick + 1),
						{
							color = Props.pick(rng, Props.GRASS),
							material = M.Grass,
							shadow = false,
						}
					)
				end
				-- something growing against the outside
				local foot = out * C(rng:NextNumber(-9, 9), 0, -rng:NextNumber(4, 7))
				local what = rng:NextNumber()
				if rng:NextNumber() < 0.3 or side == 2 and math.abs(from + to) < 100 then -- the mound is there
					what = 2 -- left bare
				end
				if what > 1 then
					what = 0
				elseif side == 0 then
					Props.grass(fine, foot, rng, 6, 2)
				elseif what < 0.4 then
					Props.grass(fine, foot, rng, rng:NextNumber(8, 14), 3)
				elseif what < 0.7 then
					local petal = Props.pick(rng, Props.PETALS)
					Props.bloom(fine, foot, rng:NextNumber(6, 9), petal)
					Props.bloom(fine, foot * C(4, 0, -2), rng:NextNumber(4, 7), petal)
				else
					Kit.block(fine, foot * C(0, 1, 0) * CFrame.Angles(0, what * 9, 0), V(6, 4.2, 4.6), {
						color = Props.pick(rng, Props.STONE),
						material = M.Slate,
					})
					Kit.block(fine, foot * C(0.4, 3.4, 0), V(3.6, 0.8, 3), {
						color = Props.GRASS[1],
						material = M.Grass,
						shadow = false,
					})
				end
				if from > -rim then -- the corners have their own stones
					Props.pebble(model, edge * C(from, 0, -rim), rng, rng:NextNumber(8.6, 10))
				end
			else
				to = 16.65
			end
			from = to
		end
		-- a cut-stone corner with a lantern
		local corner = edge * C(-rim - 1, 0, -rim - 1)
		local stone = Props.STONE[side + 1]
		Kit.block(model, corner * C(0, 2.4, 0), V(10, 4.8, 10), { color = stone, studs = "top" })
		Kit.block(
			model,
			corner * C(0, 6, 0),
			V(7.4, 2.6, 7.4),
			{ color = Kit.shade(stone, 0.16), studs = "all" }
		)
		Kit.block(model, corner * C(0, 9.4, 0), V(4, 4.4, 4), {
			color = rgb(255, 214, 128),
			material = M.Neon,
			shadow = false,
		})
		Kit.block(model, corner * C(0, 12.2, 0), V(6.6, 1.4, 6.6), { color = Props.BARK, material = M.Wood })
	end
	-- gate posts carved from twigs, and a mound behind the bed so a home reads from across the yard
	for _, x in { -16, 16 } do
		local post = plot * C(x, 0, -rim)
		Kit.block(model, post * C(0, 7, 0), V(3.4, 14, 3.4), { color = Props.BARK, material = M.Wood })
		for _, y in { 3, 10.6 } do
			Kit.block(
				fine,
				post * C(0, y, 0),
				V(4.2, 1.2, 4.2),
				{ color = rgb(236, 200, 140), shadow = false }
			)
		end
		Props.mushroom(model, post * C(0, 10.4, 0), 6.4, rgb(226, 88, 66), true)
		Props.grass(fine, post * C(if x < 0 then -3 else 3, 0, 1), rng, 7, 3)
	end
	Ground.mound(model, fine, Layout.mound(slot), rng)
end

function Ground.plots(model: Model, rng: Random)
	for slot = 1, Game.MAX_PLAYERS do
		Ground.plot(model, slot, rng)
	end
end

return Ground
