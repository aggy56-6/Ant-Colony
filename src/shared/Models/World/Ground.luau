--!strict
-- Lawn, soil paths and the six plot beds. One invisible slab at y = 0 is the floor to walk on; the grass is
-- drawn a little lower so paths and beds can sit well above it without z-fighting from across the yard. (The grass
-- collides too: the default camera passes through invisible parts.)
--
-- Heights of everything flat, at least 0.04 apart where two can overlap: lawn -0.34, stripes -0.28, patches -0.22 to
-- -0.14, verge -0.1, puddles -0.05, paths 0 and 0.04, plot rim 0.09, bed 0.14, clods 0.19, owned land 0.24, placing grid
-- 0.31. Site floors start at 0.2 and the market's at 0.18.
local Territories = require(script.Parent.Parent.Parent.Config.Territories)
local Game = require(script.Parent.Parent.Parent.Config.Game)
local Kit = require(script.Parent.Parent.Kit)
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
		C(0, -8, 0),
		V(size, 16, size),
		{ transparency = 1, collide = true, shadow = false, name = "Floor" }
	)
	Kit.block(
		model,
		C(0, -8.34, 0),
		V(size, 16, size),
		{ color = LAWN, material = M.Grass, collide = true, shadow = false }
	)
	for x = -1, 1 do
		for z = -1, 1 do
			if x ~= 0 or z ~= 0 then
				Kit.block(
					model,
					C(x * size, -8.5, z * size),
					V(size, 16, size),
					{ color = FAR, material = M.Grass, shadow = false }
				)
			end
		end
	end
	-- mowing stripes
	local width = Layout.YARD * 2 / 13
	for i = 1, 13, 2 do
		Kit.block(
			model,
			C(-Layout.YARD + (i - 0.5) * width, -0.78, 0),
			V(width, 1, Layout.YARD * 2),
			{ color = STRIPE, material = M.Grass, shadow = false }
		)
	end
	for i = 1, 26 do
		local r = Layout.YARD - 90
		local spot = C(rng:NextNumber(-r, r), 0, rng:NextNumber(-r, r))
		Props.disc(
			model,
			spot,
			-0.22 + i % 3 * 0.04,
			rng:NextNumber(50, 130),
			Props.pick(rng, PATCHES),
			M.Grass
		)
	end
end

-- Trims a lane so it stops just inside the territory rings at its ends.
local function visible(lane: Layout.Lane): (Vector3, Vector3)
	local a, b = lane.a, lane.b
	local dir = (b - a).Unit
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
		local function strip(width: number, y: number, color: Color3)
			Kit.block(
				model,
				frame * C(0, y - 0.5, 0),
				V(width, 1, length),
				{ color = color, material = M.Ground, shadow = false }
			)
		end
		strip(lane.width + 3, -0.1, VERGE)
		strip(lane.width - 3, index % 2 * 0.04, PATH)
		-- overlapping puddles of soil break the ruler-straight edge
		local steps = math.max(2, math.round(length / 34))
		for i = 1, steps do
			local along = ((i - 0.5) / steps - 0.5) * length
			local side = if i % 2 == 0 then 1 else -1
			local spot = frame * C(side * rng:NextNumber(1, 2.6), 0, along)
			Props.disc(model, spot, -0.05, lane.width * rng:NextNumber(0.92, 1.12), PATH)
			if lane.width > 12 and i % 2 == 1 then
				local rim = frame * C(-side * (lane.width / 2 + rng:NextNumber(1.5, 3)), 0, along)
				Props.pebble(model, rim, rng, rng:NextNumber(2, 4))
			end
		end
	end
end

function Ground.plot(model: Model, slot: number, rng: Random)
	local plot = Territories.plotCFrame(slot)
	local half = Layout.PLOT_HALF
	Kit.block(
		model,
		plot * C(0, -0.41, 0),
		V(half * 2 + 10, 1, half * 2 + 10),
		{ color = rgb(120, 86, 58), material = M.Ground, shadow = false }
	)
	Kit.block(
		model,
		plot * C(0, -0.36, 0),
		V(half * 2, 1, half * 2),
		{ color = rgb(140, 102, 70), material = M.Ground, shadow = false, name = "Bed" }
	)
	for _ = 1, 6 do -- clods, so unowned soil isn't a flat sheet
		local r = half - 22
		local clod = plot * C(rng:NextNumber(-r, r), 0, rng:NextNumber(-r, r))
		Props.disc(model, clod, 0.19, rng:NextNumber(22, 42), rgb(130, 94, 64))
	end
	-- border: twigs laid end to end with a gap for the gate, stones at the joints
	local rim = half + 3.5
	for side = 0, 3 do
		local edge = plot * CFrame.Angles(0, side * math.pi / 2, 0)
		local from = -rim
		while from < rim - 1 do
			local to = from + 32.6
			if to > rim - 6 then -- no stub buried in the corner stone
				to = rim
			end
			if side == 0 and from > -40 and from < 0 then
				to = -16
			end
			local y = 1.6 + rng:NextNumber(-0.3, 0.3)
			if not (side == 0 and from >= -16 and from < 16) then
				Kit.limb(
					model,
					edge * V(from + 1, y, -rim + rng:NextNumber(-1, 1)),
					edge * V(to - 1, y, -rim + rng:NextNumber(-1, 1)),
					rng:NextNumber(2.6, 3.6),
					{ color = Kit.shade(Props.BARK, rng:NextNumber(0, 0.25)), material = M.Wood }
				)
				Props.pebble(model, edge * C(from, 0, -rim), rng, rng:NextNumber(5, 8))
			else
				to = 16
			end
			from = to
		end
	end
	-- gate posts carved from twigs, and a mound behind the bed so a home reads from across the yard
	for _, x in { -16, 16 } do
		local post = plot * C(x, 0, -rim)
		Kit.cylinder(model, post * C(0, 7, 0), 14, 3.4, { color = Props.BARK, material = M.Wood })
		Kit.egg(model, post * C(0, 14.4, 0), V(5, 3.4, 5), { color = rgb(226, 88, 66) })
		Props.grass(model, post * C(if x < 0 then -3 else 3, 0, 1), rng, 7, 3)
	end
	local mound = plot * C(0, 0, half + 46)
	Kit.cylinder(model, mound * C(0, 10, 0), 20, 48, { transparency = 1, collide = true, shadow = false })
	Kit.egg(model, mound * C(0, 3, 0), V(84, 34, 84), { color = rgb(166, 120, 80), material = M.Ground })
	Kit.egg(model, mound * C(0, 10, 0), V(54, 42, 54), { color = rgb(180, 132, 88), material = M.Ground })
	Kit.cylinder(model, mound * C(0, 29.6, 0), 5, 24, { color = rgb(194, 146, 100), material = M.Ground })
	Kit.cylinder(model, mound * C(0, 32.2, 0), 0.6, 17, { color = rgb(70, 46, 34), shadow = false })
	-- somebody is home: a doorway, lit windows and moss on the shoulders
	Kit.cylinder(
		model,
		mound * C(0, 6, -36) * CFrame.Angles(math.pi / 2, 0, 0),
		14,
		20,
		{ color = rgb(206, 158, 108), material = M.Ground }
	)
	Kit.cylinder(
		model,
		mound * C(0, 6, -36.4) * CFrame.Angles(math.pi / 2, 0, 0),
		14,
		15.6,
		{ color = rgb(66, 42, 32), shadow = false }
	)
	for i, x in { -0.62, 0, 0.62 } do
		local y = if i == 2 then 23 else 17
		local r = 27 * math.sqrt(1 - ((y - 10) / 21) ^ 2)
		local pane = mound
			* C(math.sin(x) * r, y, -math.cos(x) * r)
			* CFrame.Angles(0, -x, 0)
			* CFrame.Angles(math.pi / 2, 0, 0)
		Kit.cylinder(model, pane, 2.4, 7.4, { color = rgb(120, 82, 56), material = M.Wood })
		Kit.cylinder(model, pane, 3, 5.4, { color = rgb(255, 208, 120), material = M.Neon, shadow = false })
	end
	for _, side in { -1, 1 } do
		Kit.egg(
			model,
			mound * C(side * 30, 11.6, -11) * CFrame.Angles(0, 0, side * -0.45),
			V(18, 4, 24),
			{ color = if side < 0 then rgb(120, 178, 66) else rgb(104, 164, 62), material = M.Grass }
		)
	end
	Kit.ring(mound, 5, 40, function(_, spot)
		Props.pebble(model, spot, rng, rng:NextNumber(5, 10))
	end)
end

function Ground.plots(model: Model, rng: Random)
	for slot = 1, Game.MAX_PLAYERS do
		Ground.plot(model, slot, rng)
	end
end

return Ground
