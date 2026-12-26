--!strict
-- One-shot visuals: shots and blows, hatching and falling, sales, collecting, digging and captured flags.
-- Most are read from replicated state, so every client sees them; "Effect" payloads cover the rest.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Types = require(Shared.Types)
local Buildings = require(Shared.Config.Buildings)
local Materials = require(Shared.Config.Materials)
local Palette = require(Shared.Config.Palette)
local Territories = require(Shared.Config.Territories)
local Units = require(Shared.Config.Units)
local Grid = require(Shared.Logic.Grid)
local Net = require(Shared.Net)
local UnitCodec = require(Shared.Net.UnitCodec)
local Client = script.Parent.Parent
local Bridge = require(Client.Bridge)
local State = require(Client.State)
local Casts = require(Client.Effects.Casts)
local Movers = require(Client.Effects.Movers)
local Particles = require(Client.Effects.Particles)
local Shake = require(Client.Effects.Shake)
local Theme = require(Client.UI.Theme)
local Labels = require(Client.World.Labels)
local UnitRenderer = require(script.Parent.UnitRenderer)

local EffectsController = {}

local SOIL = Color3.fromRGB(150, 116, 82)
local SUGAR = Color3.fromRGB(255, 252, 244)
local GOLD = Color3.fromRGB(255, 208, 92)
local THORN = Color3.fromRGB(122, 84, 52)
local STING = Color3.fromRGB(255, 236, 150)
local HEAL = Color3.fromRGB(128, 240, 190)
local ALARM = Color3.fromRGB(235, 70, 55)
local SPIT = Color3.fromRGB(190, 232, 70)
local SPIT_BY_UNIT: { [string]: Color3 } = {
	venom_adept = Color3.fromRGB(200, 96, 240),
	flying_ant = Color3.fromRGB(255, 190, 80),
	dragonfly = Color3.fromRGB(110, 226, 240),
	emperor_moth = Color3.fromRGB(255, 160, 110),
	bombardier = Color3.fromRGB(255, 150, 50),
	firefly = Color3.fromRGB(222, 255, 90),
	termite_gunner = Color3.fromRGB(236, 210, 130),
	bolas_spider = Color3.fromRGB(255, 176, 214),
	whip_scorpion = Color3.fromRGB(176, 255, 64),
}
local SILK = Color3.fromRGB(250, 246, 236)
local BLOOD = Color3.fromRGB(230, 34, 62)
local VENOM = Color3.fromRGB(204, 96, 255)
local MOON = Color3.fromRGB(150, 190, 255)
local EMBER = Color3.fromRGB(255, 122, 32)
local FLAME = Color3.fromRGB(255, 204, 84)
local NIGHT = Color3.fromRGB(26, 24, 52)
local SHOTS_PER_PACKET = 28

local lowDetail = false
local rng = Random.new()

-- Within `range` of the camera and not behind it.
local function inView(at: Vector3, range: number): boolean
	local camera = Workspace.CurrentCamera
	if not camera then
		return false
	end
	local delta = at - camera.CFrame.Position
	return delta.Magnitude < (if lowDetail then range * 0.45 else range)
		and delta:Dot(camera.CFrame.LookVector) > -10
end

local function crumbs(at: Vector3, count: number, color: Color3, size: number, force: number)
	for _ = 1, if lowDetail then count // 3 else count do
		local a = rng:NextNumber(0, 2 * math.pi)
		local out = rng:NextNumber(0.3, 1) * force
		Movers.scatter(
			{ shape = "block", size = Vector3.one * size * rng:NextNumber(0.7, 1.2), color = color },
			at,
			Vector3.new(math.cos(a) * out, rng:NextNumber(1.1, 1.8) * force, math.sin(a) * out),
			rng:NextNumber(0.7, 1.1)
		)
	end
end

local function soundAt(name: string, at: Vector3, delay: number?)
	if delay and delay > 0 then
		task.delay(delay, function()
			Bridge.soundAt:Fire(name, at)
		end)
	else
		Bridge.soundAt:Fire(name, at)
	end
end

---------------------------------------------------------------- shots

local function chest(u: UnitRenderer.Unit): Vector3
	return u.position + Vector3.new(0, u.def.radius * 0.7 + 0.6, 0)
end

local function slam(at: Vector3, radius: number, color: Color3, delay: number, heavy: boolean)
	local ground = Vector3.new(at.X, 0.25, at.Z)
	if heavy then
		soundAt("slam", ground, delay)
	end
	Movers.ring(ground, radius, color, if heavy then 0.55 else 0.35, delay, if heavy then 0.35 else 0.6)
	task.delay(delay, function()
		Particles.burst("dust", ground, SOIL, if heavy then 24 else 8, if heavy then radius * 0.45 else 2.2)
		if heavy then
			Shake.add(0.8, ground, 220)
			crumbs(ground + Vector3.yAxis, 10, SOIL, 1.1, 16)
		end
	end)
end

local function shot(from: UnitRenderer.Unit, to: UnitRenderer.Unit)
	local def = from.def
	local muzzle = UnitRenderer.muzzle(from.nid)
	local a, b = muzzle or chest(from), chest(to)
	local color = SPIT_BY_UNIT[def.id] or SPIT
	local delay = UnitRenderer.strikeDelay(def)
	local big = math.clamp(def.scale, 0.8, 3)
	if def.heal then
		soundAt("heal", b, delay)
		Movers.throw(
			{ shape = "ball", size = Vector3.one * 0.7, color = HEAL, neon = true },
			a,
			b,
			3,
			40,
			delay,
			function()
				Particles.burst("spark", b, HEAL, 5, 0.9)
			end
		)
	elseif def.projectile == "spit" then
		local size = 0.45 * big
		soundAt("spit", a, delay)
		Movers.throw(
			{ shape = "ball", size = Vector3.one * size, color = color, neon = true },
			a,
			b,
			(b - a).Magnitude * 0.07,
			85,
			delay,
			function()
				if def.splash then
					slam(b, def.splash, color, 0, false)
				elseif not lowDetail then
					Particles.burst("splash", b, color, 4, size * 1.6)
				end
			end
		)
	elseif def.projectile == "glob" then
		local ground = Vector3.new(b.X, to.position.Y + 0.3, b.Z)
		Movers.throw(
			{ shape = "ball", size = Vector3.one * big, color = color, neon = true },
			if muzzle then muzzle else a + Vector3.new(0, def.radius * 0.6, 0),
			ground,
			(b - a).Magnitude * 0.28,
			60,
			delay,
			function()
				soundAt("splat", ground)
				Movers.ring(ground, def.splash or 6, color, 0.45, 0, 0.35)
				Particles.burst("splash", ground, color, if lowDetail then 6 else 14, big * 1.5)
				local power = Units.powers[def.id]
				if power and power.kind == "cloud" then -- stays as long as it burns
					Movers.cloud(
						ground,
						power.radius :: number,
						color,
						power.seconds :: number,
						if lowDetail then 2 else 5
					)
				end
			end
		)
	elseif def.projectile == "beam" then
		soundAt("zap", a, delay)
		Movers.beam(a, b, 0.4 * big, color, 0.22, delay)
		Movers.flash(b, 1.6 * big, color, 0.2, delay)
	elseif def.projectile == "sting" then
		soundAt("zap", b, delay)
		if not from.fly and (b - a).Magnitude > from.def.radius + to.def.radius + 6 then
			Movers.beam(a, b, 0.12 * big, STING, 0.12, delay)
		end
		Movers.flash(b, 0.8 + 0.7 * big, STING, 0.16, delay)
		if def.splash and not lowDetail then
			slam(to.position, def.splash, STING, delay, def.tier >= 12)
		end
		local power = Units.powers[def.id]
		if power and power.kind == "burn" then -- ash and sparks stay on whoever was hit
			task.delay(delay, function()
				Particles.burst("spark", b, EMBER, if lowDetail then 3 else 9, 1.1 * big)
			end)
			Movers.ring(
				Vector3.new(b.X, 0.4, b.Z),
				to.def.radius * 1.9,
				EMBER,
				0.5,
				delay,
				if lowDetail then 0.7 else 0.45
			)
		elseif power and power.kind == "drain" then -- the drink flows home
			for i = 0, if lowDetail then 0 else 2 do
				Movers.throw({
					shape = "ball",
					size = Vector3.one * (0.75 - 0.12 * i) * big * 0.7,
					color = BLOOD,
					neon = true,
				}, b, chest(from), 2 + i, 26, delay + 0.12 * i)
			end
		end
	elseif def.splash then
		soundAt("bite", b, delay)
		slam(to.position, def.splash, SOIL, delay, def.tier >= 12)
	else
		local middle = a:Lerp(b, 0.6)
		soundAt("bite", middle, delay)
		task.delay(delay, function()
			Particles.burst("dust", middle, SOIL, if lowDetail then 1 else 3, 0.8 * big)
		end)
	end
end

-- A night hunter uses what no other ant has. `on` is whoever it fought last.
local function power(u: UnitRenderer.Unit, on: UnitRenderer.Unit?, delay: number)
	local kind = (Units.powers[u.def.id] :: Types.Power).kind
	if not inView(u.position, if kind == "eclipse" then 420 else 190) then
		return
	end
	if kind == "eclipse" then
		local radius = (Units.powers[u.def.id] :: Types.Power).radius :: number
		local ground = Vector3.new(u.position.X, 0.4, u.position.Z)
		local at = delay + 0.6 -- the moon is up
		soundAt("queen", ground, at)
		Movers.ring(ground, radius, NIGHT, 1.1, at, 0.35)
		Movers.ring(ground + Vector3.new(0, 0.2, 0), radius, MOON, 0.8, at + 0.15, 0.5)
		Movers.flash(u.position + Vector3.new(0, 9 * u.def.scale, 0), 9 * u.def.scale, MOON, 0.45, at)
	elseif kind == "reborn" then
		local ground = Vector3.new(u.position.X, 0.4, u.position.Z)
		local size = u.def.scale
		soundAt("slam", ground)
		soundAt("queen", ground, 0.45)
		Particles.burst("dust", ground, NIGHT, if lowDetail then 4 else 12, 2) -- what it was
		Movers.flash(u.position, 4 * size, EMBER, 0.3, 0.3)
		Movers.flash(u.position + Vector3.new(0, 2 * size, 0), 7 * size, FLAME, 0.45, 0.45)
		Movers.beam(ground, ground + Vector3.new(0, 26, 0), 1.6 * size, FLAME, 0.5, 0.4)
		Movers.ring(ground, 8 * size, EMBER, 0.6, 0.4, 0.3)
		Movers.ring(ground + Vector3.new(0, 0.2, 0), 5 * size, FLAME, 0.5, 0.5, 0.4)
		task.delay(0.45, function()
			Particles.burst("spark", u.position, FLAME, if lowDetail then 6 else 22, 2.4)
		end)
	elseif kind == "pull" then
		local radius = (Units.powers[u.def.id] :: Types.Power).radius :: number
		local ground = Vector3.new(u.position.X, 0.4, u.position.Z)
		soundAt("slam", ground, delay)
		-- wide first and narrow after, so the rings seem to close in on the knight
		for i, share in { 1, 0.62, 0.3 } do
			Movers.ring(
				ground + Vector3.new(0, 0.15 * i, 0),
				radius * share,
				if i == 2 then FLAME else NIGHT,
				0.34,
				delay + 0.14 * i,
				0.3
			)
		end
		Movers.flash(
			u.position + Vector3.new(0, 3 * u.def.scale, 0),
			5 * u.def.scale,
			FLAME,
			0.35,
			delay + 0.2
		)
	elseif kind == "ambush" then
		local hit = UnitRenderer.strikeDelay(u.def)
		Particles.burst("dust", u.position + Vector3.yAxis, NIGHT, if lowDetail then 4 else 10, 2)
		if on then
			local at = chest(on)
			soundAt("slam", at, hit)
			Movers.flash(at, 4 * u.def.scale, ALARM, 0.25, hit)
			Movers.ring(Vector3.new(at.X, 0.4, at.Z), 5 * u.def.scale, ALARM, 0.35, hit, 0.4)
		end
	elseif on and kind == "web" then
		local at = Vector3.new(on.position.X, 0.7, on.position.Z)
		soundAt("splat", at)
		Movers.beam(chest(u), chest(on), 0.18, SILK, 0.6, 0)
		Movers.ring(at, on.def.radius * 2.2, SILK, 0.35, 0, 0.3)
	elseif on and kind == "raise" then
		local at = Vector3.new(on.position.X, 0.6, on.position.Z)
		soundAt("mutate", at, delay)
		Movers.beam(chest(u), at, 0.3 * u.def.scale, VENOM, 0.6, delay + 0.25)
		Movers.ring(at, on.def.radius * 2.6, VENOM, 0.9, delay + 0.25, 0.3)
		task.delay(delay + 0.4, function()
			Particles.burst("spark", at, VENOM, if lowDetail then 5 else 14, 1.4)
		end)
	end
end

local function onShots(packet: buffer)
	local shown = 0
	for _, s in UnitCodec.decodeShots(packet) do
		local from, to = UnitRenderer.get(s.from), UnitRenderer.get(s.to)
		if from and to and from ~= to and inView(to.position, if from.def.tier >= 12 then 500 else 190) then
			shot(from, to)
			shown += 1
			if shown >= SHOTS_PER_PACKET then
				return
			end
		end
	end
end

---------------------------------------------------------------- places

local function buildingAt(slot: number, b: { id: string, x: number, z: number, rot: number }): Vector3?
	local def = Buildings.byId[b.id]
	return if def
		then (Territories.plotCFrame(slot) * Grid.localCFrame(def, b.x, b.z, b.rot)).Position
		else nil
end

local function mySlot(): number?
	local mine = tostring((Players.LocalPlayer :: Player).UserId)
	for slot, plot in State.world.plots do
		if plot.owner == mine then
			return tonumber(slot)
		end
	end
	return nil
end

local function thornShots(list: { { slot: string, uid: string, target: number } })
	for _, s in list do
		local plot = State.world.plots[s.slot]
		local b = plot and plot.buildings[s.uid]
		local target = UnitRenderer.get(s.target)
		local from = b and buildingAt(tonumber(s.slot) or 1, b)
		if from and target and inView(from, 220) then
			local to = chest(target)
			Movers.throw(
				{ shape = "block", size = Vector3.new(0.3, 0.3, 2), color = THORN },
				from + Vector3.new(0, 7, 0),
				to,
				2,
				110,
				0,
				function()
					Particles.burst("dust", to, SOIL, 2, 0.8)
					soundAt("bite", to)
				end
			)
		end
	end
end

local function sale(payload: { total: number, auto: boolean })
	local character = (Players.LocalPlayer :: Player).Character
	if payload.auto or not character then
		return
	end
	local at = character:GetPivot().Position + Vector3.new(0, 2, 0)
	local cubes = math.clamp(math.floor(math.log10(math.max(10, payload.total)) * 5), 6, 32)
	crumbs(at, cubes, SUGAR, 0.75, 13)
	Particles.burst("spark", at, GOLD, if lowDetail then 6 else 18, 1.2)
end

local function onEffect(name: string, payload: any)
	if name == "thornShots" then
		thornShots(payload)
	elseif name == "sale" then
		sale(payload)
	elseif name == "drip" then -- an Amber Seep paid
		local slot = mySlot()
		local b = State.me.buildings[payload.uid]
		local at = slot and b and buildingAt(slot, b)
		if at and inView(at, 420) then
			Labels.gain(at + Vector3.new(0, 7, 0), payload.amber, Theme.amber)
			Particles.burst("spark", at + Vector3.new(0, 4, 0), GOLD, 26, 2)
			Bridge.sound:Fire("collect")
		end
	elseif name == "mutation" then
		local slot = mySlot()
		local b = State.me.buildings[payload.uid]
		local at = slot and b and buildingAt(slot, b)
		if at then
			Movers.ring(at + Vector3.new(0, 0.3, 0), 12, GOLD, 0.8, 0, 0.4)
			Particles.burst("spark", at + Vector3.new(0, 5, 0), GOLD, 26, 2)
		end
	elseif name == "reinforcements" then
		local at = Vector3.new(payload.x, 0.5, payload.z)
		if inView(at, 420) then
			-- the ground breaks open under each of them, one after the other
			slam(at, 26, ALARM, 0, true)
			local out = at - Territories.byId[payload.territory].position
			local along = Vector3.new(-out.Z, 0, out.X).Unit
			for i = 1, math.min(payload.count, if lowDetail then 2 else 6) do
				local spot = at + along * ((i // 2) * (if i % 2 == 0 then 6 else -6))
				slam(spot, 10, ALARM, 0.12 * i, false)
				crumbs(spot, if payload.elite then 12 else 7, SOIL, 1.1, 16)
			end
		end
	elseif name == "spell" then
		Casts.play(payload, tonumber(payload.by) == mySlot())
	elseif name == "bossDefeated" then
		local at = Territories.byId.picnic.position + Vector3.new(0, 4, 0)
		Movers.ring(at, 60, GOLD, 1.2, 0, 0.4)
		crumbs(at, 30, SUGAR, 1.6, 26)
		Bridge.sound:Fire("queen")
		Particles.burst("spark", at, GOLD, 40, 4)
	end
end

---------------------------------------------------------------- state watchers

-- Captured: a wave in the new owner's colour rolls out from the flag, for everyone nearby.
local owners: { [string]: string } = {}
local function watchTerritories(territories: { [string]: Types.PublicTerritory }?)
	if not territories then
		return
	end
	local me = tostring((Players.LocalPlayer :: Player).UserId)
	for id, t in territories do
		local owner = t.owner or ""
		local before = owners[id]
		owners[id] = owner
		if before and before ~= owner and before == me then
			Bridge.sound:Fire("lost")
		end
		if before == nil or before == owner or owner == "" then
			continue
		end
		local def = Territories.byId[id]
		if not def or not inView(def.position, 420) then
			continue
		end
		Shake.add(0.5, def.position, 200)
		local color = GOLD
		for slot, plot in State.world.plots do
			if plot.owner == owner then
				color = Palette.colony[plot.color or 0] or GOLD
				UnitRenderer.cheer(tonumber(slot) or 0, def.position, def.radius * 1.6)
			end
		end
		local ground = def.position + Vector3.new(0, 0.3, 0)
		Movers.ring(ground, def.radius * 1.15, color, 0.9, 0, 0.3)
		Movers.ring(ground, def.radius * 0.8, SUGAR, 0.8, 0.18, 0.55)
		Particles.burst(
			"spark",
			def.position + Vector3.new(0, 12, 0),
			color,
			if lowDetail then 10 else 30,
			2.4
		)
		crumbs(def.position + Vector3.new(0, 10, 0), 12, color, 0.9, 14)
	end
end

type Seen = { stored: number, built: boolean }
local seen: { [string]: Seen } = {}
local digging: { Vector3 } = {}
local firstLook = true
local function watchBuildings(buildings: { [string]: Types.Building }?)
	local slot = mySlot()
	if not buildings or not slot then
		return
	end
	table.clear(digging)
	for uid, b in buildings do
		local old = seen[uid]
		if not old then
			old = { stored = b.stored, built = b.built }
			seen[uid] = old
			local at = if firstLook then nil else buildingAt(slot, b)
			if at then
				Particles.burst("dust", at + Vector3.yAxis, SOIL, 12, 3)
			end
		else
			local at = if (b.built and not old.built) or b.stored < old.stored - 0.5
				then buildingAt(slot, b)
				else nil
			if at then
				if b.built and not old.built then
					soundAt("built", at)
					Shake.add(0.35, at)
					Movers.ring(at + Vector3.new(0, 0.3, 0), 11, GOLD, 0.6, 0, 0.5)
					Particles.burst("dust", at + Vector3.yAxis, SOIL, 14, 3.5)
					Particles.burst("spark", at + Vector3.new(0, 5, 0), GOLD, 12, 1.6)
				elseif inView(at, 160) then
					local def = Buildings.byId[b.id]
					local material = def and def.material and Materials.byId[def.material]
					crumbs(at + Vector3.new(0, 4, 0), 6, if material then material.color else SUGAR, 0.8, 10)
				end
			end
			old.stored, old.built = b.stored, b.built
		end
		if not b.built and b.doneAt then
			local at = buildingAt(slot, b)
			if at then
				table.insert(digging, at)
			end
		end
	end
	for uid in seen do
		if not buildings[uid] then
			seen[uid] = nil
		end
	end
	firstLook = false
end

local function digDust()
	while true do
		task.wait(if lowDetail then 1.6 else 0.7)
		for _, at in digging do
			if inView(at, 170) then
				local a = rng:NextNumber(0, 2 * math.pi)
				local spot = at + Vector3.new(math.cos(a) * 4, 0.8, math.sin(a) * 4)
				Particles.burst("dust", spot, SOIL, 3, 1.8)
				soundAt("dig", spot)
				crumbs(spot, 1, SOIL, 0.7, 9)
			end
		end
	end
end

function EffectsController.Init()
	local folder = Instance.new("Folder")
	folder.Name = "Effects"
	folder.Parent = Workspace
	Movers.Init(folder)
	Particles.Init(folder)
	Net.on("Effect", onEffect)
	Net.on("UnitShots", onShots)
	UnitRenderer.power:Connect(power)
	UnitRenderer.hatched:Connect(function(u: UnitRenderer.Unit)
		if inView(u.position, 150) then
			soundAt("hatch", u.position)
			Particles.burst("dust", Vector3.new(u.position.X, 0.6, u.position.Z), SOIL, 6, u.def.radius * 1.1)
		end
	end)
	UnitRenderer.died:Connect(function(u: UnitRenderer.Unit)
		local boss = u.def.tier >= 12
		if inView(u.position, if boss then 600 else 170) then
			soundAt("poof", u.position)
			Particles.burst(
				"dust",
				Vector3.new(u.position.X, 0.8, u.position.Z),
				SOIL,
				if boss then 40 else 5,
				u.def.radius * 1.2
			)
			if boss then
				slam(u.position, 40, GOLD, 0.35, true)
			end
		end
	end)
end

function EffectsController.Start()
	State.observe("me.settings.lowDetail", function(value: any)
		lowDetail = value == true
		Casts.low = lowDetail
	end)
	State.observe("world.territories", watchTerritories)
	State.observe("me.buildings", watchBuildings)
	task.spawn(digDust)
	RunService.PreRender:Connect(Movers.step)
end
return EffectsController
