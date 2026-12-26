--!strict
-- How the queen comes in the film: workers gather round a giant egg, lightning strikes it and she rises out of the shell.
-- Made for the trailer; in the game she comes to the Royal Court. Seconds are those of the take.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent.Parent
local Ants = require(Shared.Models.Ants)
local Kit = require(Shared.Models.Kit)
local Queens = require(Shared.Models.Queens)
local Trove = require(Shared.Util.Trove)
local Weather = require(Client.World.Weather)
local Odds = require(script.Parent.Odds)

local V, rgb = Vector3.new, Kit.rgb
local AWAY = CFrame.new(0, 9000, 0)
local STRIKE = 1.1 -- the lightning; everything before it leads up to it
local SHOW = 2.6 -- seconds her entrance takes
local SCALE = 1.4
local EGG = V(7, 9.4, 7)
local SHELL, GLOW = rgb(226, 220, 250), rgb(150, 190, 255)
local WORKERS = 12
local SHARDS = 22
local BOLTS, PIECES = 5, 9

local Storm = { STRIKE = STRIKE }

type Bolt = { parts: { Part }, turn: number }

-- `ground` is where the egg stands, with the camera at -Z of it.
function Storm.start(trove: Trove.Trove, ground: CFrame, colony: Color3, screen: Instance): (number) -> ()
	Weather.set("storm")
	trove:add(function()
		Weather.set(nil)
	end)
	-- darker than the game's own storm, and what is far away is soft: the egg and the queen are what to look at
	local gloom = trove:add(Instance.new("ColorCorrectionEffect"))
	gloom.Brightness, gloom.Contrast, gloom.Saturation = -0.06, 0.12, -0.05
	gloom.TintColor = rgb(196, 208, 242)
	gloom.Parent = Lighting
	local lens = trove:add(Instance.new("DepthOfFieldEffect"))
	lens.FocusDistance, lens.InFocusRadius, lens.NearIntensity, lens.FarIntensity = 19, 14, 0, 0.75
	lens.Parent = Lighting
	local folder = trove:add(Instance.new("Folder"))
	folder.Name = "Storm"
	local rng = Kit.random("storm")

	-- the egg in its nest of dirt
	Kit.ring(ground, 16, 4.6, function(_, spot)
		local size = rng:NextNumber(1.6, 2.8)
		Kit.ball(
			folder,
			spot * CFrame.new(0, size * 0.1, 0),
			size,
			{ color = rgb(112, 76, 50):Lerp(rgb(140, 98, 64), rng:NextNumber()) }
		)
	end)
	local egg = Kit.egg(folder, ground * CFrame.new(0, EGG.Y / 2, 0), EGG, { color = SHELL })
	local lamp = Kit.light(egg, GLOW, 34, 0)
	local cracks: { { part: Part, at: CFrame, from: number } } = {}
	for i = 1, 11 do
		-- on the shell, in a jagged line round the front and down
		local a, up = math.rad(-68 + i * 12), 1.5 + (i % 2) * 1.1 + i * 0.16
		local out = math.sqrt(math.max(0, 1 - (up / (EGG.Y / 2)) ^ 2)) * EGG.X / 2
		local at = CFrame.new(math.sin(a) * out, up, -math.cos(a) * out)
			* CFrame.Angles(0, -a, 0)
			* CFrame.Angles(0, 0, if i % 2 == 0 then 0.8 else -0.8)
		table.insert(cracks, {
			part = Kit.block(folder, AWAY, V(0.24, 1.7, 0.3), {
				color = GLOW,
				material = Enum.Material.Neon,
				shadow = false,
			}),
			at = at,
			from = 0.15 + i * 0.075,
		})
	end
	local shards: { { part: Part, at: Vector3, push: Vector3, spin: Vector3 } } = {}
	for i = 1, SHARDS do
		local a, up = i * 2.4, rng:NextNumber(0.5, EGG.Y - 1)
		table.insert(shards, {
			part = Kit.block(
				folder,
				AWAY,
				V(rng:NextNumber(1, 2.4), rng:NextNumber(1, 2.4), 0.4),
				{ color = SHELL }
			),
			at = V(math.cos(a) * 2.6, up, math.sin(a) * 2.6),
			push = V(
				math.cos(a) * rng:NextNumber(9, 20),
				rng:NextNumber(10, 26),
				math.sin(a) * rng:NextNumber(9, 20)
			),
			spin = V(rng:NextNumber(-9, 9), rng:NextNumber(-9, 9), rng:NextNumber(-9, 9)),
		})
	end
	local wave = Kit.cylinder(folder, ground, 0.3, 1, {
		color = GLOW,
		material = Enum.Material.Neon,
		transparency = 1,
		shadow = false,
	})

	local bolts: { Bolt } = {}
	for i = 1, BOLTS do
		local parts = {}
		for _ = 1, PIECES do
			table.insert(
				parts,
				Kit.block(folder, AWAY, Vector3.one, {
					color = if i == 1 then rgb(240, 244, 255) else GLOW,
					material = Enum.Material.Neon,
					shadow = false,
				})
			)
		end
		bolts[i] = { parts = parts, turn = -1 }
	end
	-- A new jagged way from `a` to `b` some twenty times a second; nil puts it away.
	local function strike(bolt: Bolt, t: number, a: Vector3?, b: Vector3?, thick: number, wild: number)
		local turn = if a and b then math.floor(t * 20) else -1
		if turn == bolt.turn then
			return
		end
		bolt.turn = turn
		if not a or not b then
			for _, part in bolt.parts do
				part.CFrame = AWAY
			end
			return
		end
		local last = a
		for i, part in bolt.parts do
			local to = a:Lerp(b, i / PIECES)
			if i < PIECES then
				to += V(
					rng:NextNumber(-wild, wild),
					rng:NextNumber(-wild, wild) * 0.5,
					rng:NextNumber(-wild, wild)
				)
			end
			part.Size = V(thick, thick, (to - last).Magnitude + thick)
			part.CFrame = ground * CFrame.lookAt((last + to) / 2, to)
			last = to
		end
	end

	-- those who see it: a half ring, open towards the camera
	local crowd: { { rig: Ants.Rig, turn: number, out: number } } = {}
	for i = 1, WORKERS do
		local rig = Ants.build("worker", colony, 1.05)
		rig.model.Parent = folder
		table.insert(crowd, {
			rig = rig,
			turn = -0.45 + (math.pi + 0.9) * (i - 1) / (WORKERS - 1),
			out = 9.5 + (i % 3) * 2.2,
		})
	end
	local queen = Queens.build("tempest", SCALE)
	queen.model.Parent = folder
	local shape: { CFrame } = {}
	for i in queen.parts do
		shape[i] = AWAY
	end

	local flash = trove:add(Instance.new("Frame"))
	flash.Size = UDim2.fromScale(1, 1)
	flash.BorderSizePixel = 0
	flash.BackgroundColor3 = rgb(236, 240, 255)
	flash.BackgroundTransparency = 1
	flash.Parent = screen
	local odds = Odds.start(screen, "tempest", STRIKE)
	folder.Parent = Workspace

	local pose: Ants.State = { moving = 0, attack = 0, fly = false, gait = 0 }
	local top = V(6, 95, 26)
	return function(t: number)
		odds(t)
		local after = t - STRIKE
		local born = after >= 0
		-- the shell shakes harder the nearer it is
		local tremble = if born then 0 else (t / STRIKE) ^ 2 * 0.09
		egg.CFrame = if born
			then AWAY
			else ground
				* CFrame.Angles(math.sin(t * 47) * tremble, 0, math.sin(t * 39) * tremble)
				* CFrame.new(0, EGG.Y / 2, 0)
		for _, crack in cracks do
			crack.part.CFrame = if born or t < crack.from then AWAY else egg.CFrame * crack.at
		end
		lamp.Brightness = if born then 0 else 0.4 + 5 * (t / STRIKE) ^ 3
		for _, shard in shards do
			if born then
				local p = shard.at + shard.push * after - V(0, 34 * after * after, 0)
				local turned = shard.spin * math.min(after, 1)
				shard.part.CFrame = ground
					* CFrame.new(p.X, math.max(0.25, p.Y), p.Z)
					* CFrame.Angles(turned.X, turned.Y, turned.Z)
			else
				shard.part.CFrame = AWAY
			end
		end
		local spread = math.clamp(after / 0.45, 0, 1)
		wave.Size = V(0.3, 2 + 44 * spread, 2 + 44 * spread)
		wave.Transparency = if born then 0.25 + 0.75 * spread else 1
		-- one flash, no strobe
		flash.BackgroundTransparency = if born then math.min(1, 0.12 + after / 0.34) else 1

		strike(
			bolts[1],
			t,
			if math.abs(after - 0.09) < 0.13 then top else nil,
			V(0, if born then 4 else EGG.Y, 0),
			0.9,
			4.5
		)
		strike(
			bolts[2],
			t,
			if math.abs(after - 0.07) < 0.1 then top:Lerp(Vector3.zero, 0.45) else nil,
			V(-17, 0, 12),
			0.35,
			3
		)
		strike(bolts[3], t, if math.abs(t - 0.4) < 0.08 then V(-52, 90, 90) else nil, V(-60, 0, 100), 0.7, 6)
		for n = 4, BOLTS do -- it stays in the air about her
			local side = if n == 4 then 1 else -1
			local on = born and after > 0.25 and math.sin(after * 11 + n * 2) > 0.1
			strike(bolts[n], t, if on then V(4.6 * side, 9.5, 0) else nil, V(8 * side, 0.2, -2), 0.16, 1.3)
		end

		for i, ant in crowd do
			local come = math.clamp(t / 0.95, 0, 1)
			local out = ant.out + 5 * (1 - come)
			-- thrown back a little, then they jump for joy
			out += if born then 2 * math.sin(math.min(1, after / 0.3) * math.pi / 2) else 0
			local hop = if after > 0.45 then math.abs(math.sin((after - 0.45) * 7 + i)) * 1.1 else 0
			local at = V(math.cos(ant.turn) * out, 0.24 + hop, math.sin(ant.turn) * out)
			pose.moving = if come < 1 then 1 else 0
			pose.gait = come * 5 / ant.rig.stride + i * 0.37
			local frames: { CFrame } = {}
			Ants.pose(ant.rig, ground * CFrame.lookAt(at, V(0, at.Y, 0)), t + i, pose, frames, 0)
			Workspace:BulkMoveTo(ant.rig.parts :: { any }, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
		if born then
			Queens.pose(queen, ground, t, shape, queen.enter, after / SHOW)
		end
		Workspace:BulkMoveTo(queen.parts :: { any }, shape, Enum.BulkMoveMode.FireCFrameChanged)
	end
end
return Storm
