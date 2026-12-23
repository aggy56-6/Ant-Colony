--!strict
-- The colosseum under the mound: a round floor of raked sand, a clay rim with six gates, stands dug in steps out of the
-- soil and full of ants, roots and glow-worms above. The floor stays plain, so that whatever moves on it stands out.
-- It is a bowl: nothing rises steeper than a camera looks down from behind the champion, wherever the champion stands.
local Workspace = game:GetService("Workspace")
local Kit = require(script.Parent.Parent.Kit)
local Props = require(script.Parent.Parent.World.Props)
local Trial = require(script.Parent.Parent.Parent.Config.Trial)
local V, C, rgb = Vector3.new, CFrame.new, Kit.rgb
local Angles = CFrame.Angles
local M = Enum.Material

local R: number = Trial.RADIUS
local SIDES = 24
local GATES = 6
local SAND, CLAY = rgb(214, 184, 138), rgb(158, 104, 72)
local SOIL, DEEP, ROOT = rgb(104, 72, 54), rgb(58, 42, 40), rgb(140, 102, 74)
local GLOW, WARM = rgb(122, 240, 214), rgb(255, 196, 110)
local BANNERS = { rgb(214, 62, 66), rgb(52, 120, 220), rgb(240, 178, 58) }
-- foot, depth and height of each row of seats
local ROWS = {
	{ from = R + 4, deep = 9, top = 6.5, fans = 18 },
	{ from = R + 13, deep = 9, top = 11, fans = 20 },
	{ from = R + 22, deep = 10, top = 16, fans = 22 },
}
local WALL = R + 34

local Arena = {}

-- One block of a ring of `count`, long enough to close it.
local function arc(radius: number, count: number): number
	return 2 * radius * math.tan(math.pi / count) + 0.1
end

local function floor(m: Model, fine: Instance, rng: Random)
	Kit.cylinder(
		m,
		C(0, -1, 0),
		2,
		R * 2 + 8,
		{ color = SAND, material = M.Sand, collide = true, shadow = false }
	)
	-- darker towards the edge, and a ring marked out in the middle; all quiet
	Props.hoop(m, C(), 0.14, R + 3, 9, SIDES, {
		color = Kit.shade(SAND, -0.12),
		material = M.Sand,
		shadow = false,
	})
	Props.hoop(
		m,
		C(),
		0.14,
		17,
		0.8,
		18,
		{ color = Kit.shade(SAND, 0.16), material = M.Sand, shadow = false }
	)
	Kit.cylinder(
		m,
		C(0, -0.36, 0),
		1,
		7,
		{ color = Kit.shade(SAND, 0.12), material = M.Sand, shadow = false }
	)
	for i = 1, 16 do -- rake marks and grains
		local a, r = i * 2.4, R * (0.4 + 0.5 * (i * 0.618 % 1))
		local spot = Angles(0, a, 0) * C(0, 0, -r)
		Kit.block(fine, spot * C(0, -0.36, 0), V(rng:NextNumber(5, 10), 1, 0.5), {
			color = Kit.shade(SAND, if i % 2 == 0 then -0.09 else 0.1),
			material = M.Sand,
			shadow = false,
		})
	end
	for i = 1, 18 do
		local a = i / 18 * 2 * math.pi + 0.09
		Props.pebble(
			fine,
			Angles(0, a, 0) * C(0, 0, -(R + 0.6)),
			rng,
			rng:NextNumber(1, 2.6),
			Kit.shade(CLAY, 0.2)
		)
	end
end

local function rim(m: Model, fine: Instance)
	-- the low wall: six stretches with a gate between each pair, the gates at 30, 90, ... degrees
	Kit.ring(C(), SIDES, R + 2.6, function(i, spot)
		local gate = (i - 1) % (SIDES / GATES) == SIDES / GATES / 2
		if gate then
			Kit.block(m, spot * C(0, 2.2, 1.6), V(9.4, 5.6, 3), { color = DEEP, shadow = false }) -- the dark behind
			for side = -1, 1, 2 do
				Kit.block(m, spot * C(side * 6.4, 3.4, 0), V(3.6, 7.8, 4.4), {
					color = Kit.shade(CLAY, 0.14),
					studs = "all",
					collide = true,
				})
				Kit.block(
					m,
					spot * C(side * 6.4, 7.7, 0),
					V(2.2, 1.2, 2.6),
					{ color = WARM, material = M.Neon, shadow = false }
				)
			end
			Kit.block(m, spot * C(0, 6.6, 0.2), V(9.4, 2.4, 4.6), {
				color = Kit.shade(CLAY, 0.14),
				studs = "top",
				collide = true,
			})
			for bar = -2, 2 do -- raised thorn bars
				Kit.wedge(
					fine,
					spot * C(bar * 1.8, 4.7, 1.6) * Angles(math.pi, 0, 0),
					V(0.6, 1.9, 0.6),
					{ color = rgb(238, 220, 186), shadow = false }
				)
			end
		else
			Kit.block(m, spot * C(0, 2.2, 0), V(arc(R + 2.6, SIDES), 5.6, 3), {
				color = Kit.shade(CLAY, (i % 2) * 0.06),
				material = M.Slate,
				collide = true,
			})
			Kit.block(m, spot * C(0, 5.4, 0), V(arc(R + 2.6, SIDES), 0.9, 4), {
				color = Kit.shade(CLAY, 0.24),
				studs = "top",
				shadow = false,
			})
		end
	end)
	-- cloth with a pair of crossed jaws on the wall between the gates
	for i = 1, GATES do
		for side = -1, 1, 2 do
			local spot = Angles(0, (i - 1) / GATES * 2 * math.pi + side * math.pi / SIDES * 1.0, 0)
				* C(0, 0, -(R + 1))
			Kit.block(m, spot * C(0, 3.1, 0), V(4.4, 4, 0.24), {
				color = BANNERS[(i + (side + 1) // 2) % 3 + 1],
				material = M.Fabric,
				shadow = false,
			})
			for turned = -1, 1, 2 do
				Kit.block(
					fine,
					spot * C(0, 3.2, 0.1 + turned * 0.03) * Angles(0, 0, turned * 0.7),
					V(0.5, 2.6, 0.3),
					{ color = rgb(255, 246, 222), shadow = false }
				)
			end
		end
	end
end

local FANS = {
	rgb(200, 104, 60),
	rgb(156, 66, 46),
	rgb(226, 158, 72),
	rgb(110, 76, 62),
	rgb(196, 132, 96),
	rgb(122, 142, 82),
}
-- A spectator is three blocks, and some hold up a leaf.
local function fan(parent: Instance, spot: CFrame, i: number)
	local color = FANS[i % #FANS + 1]
	local size = 1 + 0.16 * (i % 3)
	local model = Kit.model("Fan")
	model.WorldPivot = spot
	Kit.block(model, spot * C(0, 1.3 * size, 0.8), V(1.7, 2.6, 2) * size, { color = color, shadow = false })
	Kit.block(
		model,
		spot * C(0, 3.3 * size, 0) * Angles(-0.25, 0, 0),
		V(2.1, 1.7, 1.7) * size,
		{ color = Kit.shade(color, 0.12), shadow = false }
	)
	Kit.block(
		model,
		spot * C(0, 3.45 * size, -0.78 * size) * Angles(-0.25, 0, 0),
		V(1.76, 0.56, 0.3) * size,
		{ color = rgb(24, 20, 26), shadow = false }
	)
	if i % 4 == 0 then
		Kit.block(model, spot * C(1.8, 4.7, 0) * Angles(0, 0, -0.3), V(2, 2.6, 0.2), {
			color = BANNERS[i // 4 % 3 + 1],
			material = M.Fabric,
			shadow = false,
		})
	end
	model.Parent = parent
end

local function stands(m: Model)
	local crowd = Instance.new("Folder")
	crowd.Name = "Crowd"
	local count = 0
	for n, row in ROWS do
		Kit.ring(C(), SIDES, row.from + row.deep / 2, function(i, spot)
			Kit.block(
				m,
				spot * C(0, row.top / 2 - 0.6, 0),
				V(arc(row.from + row.deep, SIDES), row.top + 1.2, row.deep),
				{
					color = Kit.shade(SOIL, (i + n) % 2 * 0.07 + n * 0.02),
					material = M.Ground,
					shadow = false,
				}
			)
			if i % 2 == 1 then -- the worn edge people sit on
				Kit.block(
					m,
					spot * C(0, row.top + 0.1, row.deep / 2 - 0.5),
					V(arc(row.from, SIDES) * 1.7, 0.5, 1.3),
					{ color = Kit.shade(ROOT, 0.1), material = M.Wood, shadow = false }
				)
			end
		end)
		for i = 1, row.fans do
			local a = (i + n * 0.37 + 0.2 * math.sin(i * 7)) / row.fans * 2 * math.pi
			local turned = a % (2 * math.pi)
			-- the seats of honour are straight ahead
			if turned > 0.2 and turned < 2 * math.pi - 0.2 then
				count += 1
				fan(
					crowd,
					Angles(0, a, 0) * C(0, row.top, -(row.from + row.deep * 0.5)) * Angles(0, math.pi, 0),
					count
				)
			end
		end
	end
	crowd.Parent = m
end

-- Behind the far gate wall: a canopy, a cushion of moss and the prize, a drop of amber as big as an ant.
local function honour(m: Model)
	local box = C(0, 6, -(R + 13))
	Kit.block(m, box * C(0, 1.6, 0), V(19, 4.4, 13), { color = CLAY, studs = "top" })
	Kit.block(
		m,
		box * C(0, 4, 0),
		V(14, 0.8, 10),
		{ color = rgb(160, 40, 56), material = M.Fabric, shadow = false }
	)
	for side = -1, 1, 2 do
		Kit.block(m, box * C(side * 8.4, 9, 4), V(1.6, 11, 1.6), { color = ROOT, material = M.Wood })
		Kit.block(m, box * C(side * 8.4, 9, -4), V(1.6, 11, 1.6), { color = ROOT, material = M.Wood })
	end
	for i = 0, 4 do
		Kit.block(m, box * C(-8 + i * 4, 15, 0), V(4, 1, 12), {
			color = if i % 2 == 0 then rgb(160, 40, 56) else rgb(255, 240, 210),
			material = M.Fabric,
		})
	end
	Kit.block(m, box * C(0, 5.4, 0), V(5, 2, 5), { color = Kit.shade(CLAY, 0.3), studs = "all" })
	local prize = Kit.block(m, box * C(0, 9, 0) * Angles(0.62, 0.78, 0), V(3.6, 3.6, 3.6), {
		color = rgb(255, 170, 40),
		material = M.Neon,
		shadow = false,
	})
	Kit.block(m, box * C(0, 9, 0) * Angles(0.62, 0.78, 0), V(4.6, 4.6, 4.6), {
		color = rgb(255, 214, 130),
		material = M.Glass,
		transparency = 0.6,
		shadow = false,
	})
	Kit.light(prize, WARM, 34, 1.4)
end

local function cavern(m: Model, fine: Instance, rng: Random)
	Kit.ring(C(), 20, WALL + 5, function(i, spot)
		local behind = spot.Position.Z > 20 -- the camera hangs over this side
		local tall = if behind then 20 else rng:NextNumber(34, 46)
		Kit.block(m, spot * C(0, tall / 2 - 2, 0), V(arc(WALL + 10, 20), tall + 4, 10), {
			color = Kit.shade(DEEP, i % 3 * 0.05),
			material = M.Ground,
			shadow = false,
		})
		Kit.block(m, spot * C(0, tall * 0.3, 5.4), V(arc(WALL, 20) * 0.7, tall * 0.6, 3), {
			color = Kit.shade(SOIL, -0.2 + i % 2 * 0.06),
			material = M.Slate,
			shadow = false,
		})
		if not behind then
			-- a root comes through the soil, forks and dives into the stands
			local top = (spot * C(rng:NextNumber(-6, 6), tall + 2, 2)).Position
			local mid = (spot * C(rng:NextNumber(-8, 8), tall * 0.62, 9)).Position
			local tip = (spot * C(rng:NextNumber(-10, 10), 15, 11)).Position
			Props.bar(m, top, mid, 3.6, { color = ROOT, material = M.Wood, shadow = false })
			Props.bar(m, mid, tip, 2.4, { color = Kit.shade(ROOT, -0.1), material = M.Wood, shadow = false })
			Props.bar(fine, mid, (spot * C(rng:NextNumber(-14, 14), tall * 0.42, 9)).Position, 1.4, {
				color = Kit.shade(ROOT, 0.08),
				material = M.Wood,
				shadow = false,
			})
			-- glow-worms on their threads
			for n = 1, 3 do
				local x = (n - 2) * 5.5 + rng:NextNumber(-1.5, 1.5)
				local y = tall * rng:NextNumber(0.55, 0.85)
				local hang = rng:NextNumber(5, 10)
				Kit.block(fine, spot * C(x, y - hang / 2, 8.2), V(0.16, hang, 0.16), {
					color = rgb(190, 250, 236),
					transparency = 0.4,
					shadow = false,
				})
				Kit.block(fine, spot * C(x, y - hang, 8.2), V(0.9, 1.7, 0.9), {
					color = if n == 2 then WARM else GLOW,
					material = M.Neon,
					shadow = false,
				})
			end
		end
	end)
	-- luminous toadstools between the seats, and the light they are there for
	for i = 1, 6 do
		local a = (i - 1) / 6 * 2 * math.pi + 0.36
		local spot = Angles(0, a, 0) * C(0, ROWS[2].top, -(ROWS[2].from + 5))
		local tall = 9 + i % 2 * 3
		Kit.block(
			m,
			spot * C(0, tall / 2, 0),
			V(1.8, tall, 1.8),
			{ color = rgb(226, 238, 230), shadow = false }
		)
		local cap = Kit.block(m, spot * C(0, tall, 0), V(8, 2, 8), {
			color = if i % 2 == 0 then GLOW else rgb(170, 140, 255),
			material = M.Neon,
			shadow = false,
		})
		Kit.block(m, spot * C(0, tall + 1.5, 0), V(5, 1.4, 5), {
			color = if i % 2 == 0 then Kit.shade(GLOW, 0.4) else rgb(206, 188, 255),
			shadow = false,
		})
		Kit.light(cap, cap.Color, 44, 0.8)
	end
end

-- Lamps nobody sees, high over the sand, so that it is evenly lit wherever the arena is put.
local function lamps(m: Model)
	local function lamp(x: number, z: number)
		local at = Kit.block(m, C(x, 30, z), Vector3.one, { transparency = 1, shadow = false, name = "Lamp" })
		Kit.light(at, rgb(255, 236, 206), 60, 1.1)
	end
	lamp(0, 0)
	for i = 0, 3 do
		local at = Angles(0, (i + 0.5) * math.pi / 2, 0) * V(0, 0, -R * 0.62)
		lamp(at.X, at.Z)
	end
end

function Arena.build(): Model
	local m = Kit.model("TrialArena")
	local rng = Kit.random("trial")
	local fine = Props.fine(m)
	floor(m, fine, rng)
	rim(m, fine)
	stands(m)
	honour(m)
	cavern(m, fine, rng)
	lamps(m)
	return m
end

-- The spectators of an arena that stands where it will stay. Call the result every frame: `power` 0 = watching,
-- 1 = beside themselves. It moves a third of them a call, so a crowd costs less than one brute.
function Arena.crowd(arena: Model): (t: number, power: number) -> ()
	local crowd = arena:FindFirstChild("Crowd") :: Folder
	local fans: { { seat: CFrame, parts: { BasePart }, offsets: { CFrame } } } = {}
	for _, model in crowd:GetChildren() do
		local seat = (model :: Model):GetPivot()
		local parts, offsets = {} :: { BasePart }, {} :: { CFrame }
		for _, part in model:GetChildren() do
			table.insert(parts, part :: BasePart)
			table.insert(offsets, seat:ToObjectSpace((part :: BasePart).CFrame))
		end
		table.insert(fans, { seat = seat, parts = parts, offsets = offsets })
	end
	local turn = 0
	local parts, frames = {} :: { BasePart }, {} :: { CFrame }
	return function(t, power)
		turn = turn % 3 + 1
		table.clear(parts)
		table.clear(frames)
		for i = turn, #fans, 3 do
			local one = fans[i]
			-- a wave runs round the stands over everyone's own bouncing
			local own = math.abs(math.sin(t * (5 + i % 3) + i))
			local wave = math.max(0, math.sin(t * 2 - i * 0.33)) ^ 6
			local hop = own * (0.25 + 2 * power) + wave * 1.6 * power
			local at = one.seat
				* C(0, hop, 0)
				* Angles(0, math.sin(t * 1.3 + i) * 0.3, math.sin(t * 6 + i * 2) * 0.16 * (0.3 + power))
			for j, offset in one.offsets do
				table.insert(parts, one.parts[j])
				table.insert(frames, at * offset)
			end
		end
		Workspace:BulkMoveTo(parts :: { any }, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return Arena
