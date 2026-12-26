--!strict
-- Turns a Models/World/Sky preset into light, air and falling things, blending from whatever is showing now.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Sky = require(Shared.Models.World.Sky)
local Kit = require(Shared.Models.Kit)

local BLEND = 5 -- seconds
local INSTANT = 0.03 -- still a tween, so that it ends one that is running
local NIGHTFALL = 9 -- the same between day and night, slow enough to watch
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local V = Vector3.new

local Weather = {}
local air: Atmosphere
local grade: ColorCorrectionEffect
local clouds: { BasePart } = {}
local current: Sky.Sky = Sky.sunny
local host: Part
local lowDetail = false

type Style = {
	texture: string,
	color: Color3,
	size: number,
	rate: number,
	life: number,
	velocity: Vector3, -- of the host's emission, world space
	spread: number,
	height: number, -- of the middle of the fall, relative to the camera
	squash: number?, -- >0 stretches the sprite along its travel
	glow: number?,
	fade: number, -- transparency at its clearest
}
local styles: { [Sky.Particles]: { Style } } = {
	seeds = {
		{
			texture = SMOKE,
			color = Kit.rgb(255, 255, 250),
			size = 0.5,
			rate = 5,
			life = 14,
			velocity = V(2.4, -0.7, 1),
			spread = 25,
			height = 3,
			fade = 0.15,
		},
	},
	rain = {
		{
			texture = SMOKE,
			color = Kit.rgb(206, 226, 246),
			size = 0.55,
			rate = 260,
			life = 0.9,
			velocity = V(-5, -78, 0),
			spread = 2,
			height = 4,
			squash = 3,
			fade = 0.35,
		},
	},
	storm = {
		{
			texture = SMOKE,
			color = Kit.rgb(188, 206, 232),
			size = 0.65,
			rate = 380,
			life = 0.75,
			velocity = V(-26, -92, 6),
			spread = 3,
			height = 4,
			squash = 3,
			fade = 0.3,
		},
	},
	petals = {
		{
			texture = SMOKE,
			color = Kit.rgb(255, 166, 200),
			size = 0.9,
			rate = 16,
			life = 9,
			velocity = V(2, -4, 1.4),
			spread = 30,
			height = 2,
			squash = -0.6,
			fade = 0,
		},
		{
			texture = SMOKE,
			color = Kit.rgb(255, 240, 246),
			size = 0.7,
			rate = 9,
			life = 9,
			velocity = V(2, -3.4, 1),
			spread = 30,
			height = 2,
			squash = -0.6,
			fade = 0,
		},
	},
	dust = {
		{
			texture = SMOKE,
			color = Kit.rgb(236, 204, 152),
			size = 5,
			rate = 5,
			life = 7,
			velocity = V(9, 0.4, 2),
			spread = 12,
			height = -2,
			fade = 0.86,
		},
	},
	embers = {
		{
			texture = SPARKLE,
			color = Kit.rgb(255, 150, 70),
			size = 0.5,
			rate = 12,
			life = 7,
			velocity = V(1, 2.6, 0.6),
			spread = 40,
			height = 0,
			glow = 0.9,
			fade = 0.1,
		},
	},
	fireflies = {
		{
			texture = SPARKLE,
			color = Kit.rgb(214, 255, 120),
			size = 0.55,
			rate = 9,
			life = 8,
			velocity = V(0.8, 0.5, 0.6),
			spread = 80,
			height = -3,
			glow = 1,
			fade = 0,
		},
	},
	clods = {
		{
			texture = SMOKE,
			color = Kit.rgb(150, 104, 62),
			size = 0.6,
			rate = 14,
			life = 5,
			velocity = V(1.5, -5, 0.6),
			spread = 40,
			height = 3,
			fade = 0,
		},
		{
			texture = SMOKE,
			color = Kit.rgb(226, 190, 140),
			size = 4,
			rate = 4,
			life = 6,
			velocity = V(5, 0.6, 2),
			spread = 15,
			height = -2,
			fade = 0.86,
		},
	},
	luck = {
		{
			texture = SPARKLE,
			color = Kit.rgb(150, 255, 130),
			size = 0.8,
			rate = 14,
			life = 7,
			velocity = V(0.6, 2.4, 0.6),
			spread = 50,
			height = -1,
			glow = 0.8,
			fade = 0.05,
		},
		{
			texture = SPARKLE,
			color = Kit.rgb(255, 226, 110),
			size = 0.6,
			rate = 8,
			life = 7,
			velocity = V(0.6, 2, 0.4),
			spread = 50,
			height = -1,
			glow = 0.9,
			fade = 0.05,
		},
	},
	sugar = {
		{
			texture = SPARKLE,
			color = Kit.rgb(255, 250, 255),
			size = 0.6,
			rate = 40,
			life = 7,
			velocity = V(1, -5, 0.8),
			spread = 25,
			height = 3,
			glow = 0.6,
			fade = 0.05,
		},
	},
	amber = {
		{
			texture = SPARKLE,
			color = Kit.rgb(255, 176, 52),
			size = 0.8,
			rate = 90,
			life = 1.6,
			velocity = V(-3, -48, 1),
			spread = 4,
			height = 4,
			squash = 2,
			glow = 0.9,
			fade = 0,
		},
		{
			texture = SMOKE,
			color = Kit.rgb(255, 162, 52),
			size = 18, -- banks of fog between the camera and the ground
			rate = 6,
			life = 9,
			velocity = V(5, 0.4, 2),
			spread = 15,
			height = -8,
			squash = 0,
			glow = 0.3,
			fade = 0.87,
		},
	},
	pollen = {
		{
			texture = SMOKE,
			color = Kit.rgb(255, 220, 90),
			size = 0.45,
			rate = 26,
			life = 9,
			velocity = V(1.4, -0.6, 0.6),
			spread = 60,
			height = 2,
			glow = 0.4,
			fade = 0.1,
		},
	},
}

local function emitter(s: Style): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = s.texture
	e.Color = ColorSequence.new(s.color)
	e.Size = NumberSequence.new(s.size)
	e.Rate = s.rate * if lowDetail then 0.35 else 1
	e.Lifetime = NumberRange.new(s.life * 0.8, s.life)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Speed = NumberRange.new(s.velocity.Magnitude * 0.9, s.velocity.Magnitude)
	e.SpreadAngle = Vector2.new(s.spread, s.spread)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, s.fade),
		NumberSequenceKeypoint.new(0.8, s.fade),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.LightEmission = s.glow or 0
	e.LightInfluence = if s.glow then 0.2 else 0.8
	if s.squash then
		e.Squash = NumberSequence.new(s.squash)
	end
	if s.velocity.Y < -40 then
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
	else
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-60, 60)
	end
	e.Parent = host
	return e
end

local offset = CFrame.new()
local emitters: { ParticleEmitter } = {}
local lent = false -- somewhere without weather
local function dress(kind: Sky.Particles)
	if lent then
		return
	end
	for _, old in emitters do
		old.Enabled = false -- let what is in the air land
		task.delay(old.Lifetime.Max, function()
			old:Destroy()
		end)
	end
	emitters = {}
	local first = styles[kind][1]
	-- the sheet is tilted so "down" is the way things drift
	local down = first.velocity.Unit
	local travel = first.velocity.Magnitude * first.life
	local side = if math.abs(down.Y) > 0.99 then Vector3.xAxis else down:Cross(Vector3.yAxis).Unit
	offset = CFrame.fromMatrix(V(0, first.height, 0) - down * travel / 2, side, down * -1)
	for _, style in styles[kind] do
		table.insert(emitters, emitter(style))
	end
end

local function glide(inst: Instance, seconds: number, goal: { [string]: any })
	if seconds <= 0 then
		for key, value in goal do
			(inst :: any)[key] = value
		end
	else
		TweenService
			:Create(inst, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), goal)
			:Play()
	end
end

local function apply(sky: Sky.Sky, seconds: number, borrowed: boolean?)
	if lent and not borrowed then
		return
	end
	glide(Lighting, seconds, {
		ClockTime = sky.clock,
		Brightness = sky.brightness,
		Ambient = sky.ambient,
		OutdoorAmbient = sky.outdoor,
	})
	glide(air, seconds, {
		Density = sky.density,
		Haze = sky.haze,
		Glare = sky.glare,
		Color = sky.air,
		Decay = sky.decay,
	})
	glide(grade, seconds, {
		TintColor = sky.tint,
		Saturation = sky.saturation,
		Contrast = sky.contrast,
	})
	for _, cloud in clouds do
		glide(cloud, seconds, { Color = sky.cloud })
	end
end

-- At night the light is the night's and an event only brings its rain, embers or lightning, unless it has a night of its own.
local nights: { [Sky.Sky]: Sky.Sky } = { [Sky.sunny] = Sky.night }
local function nightOf(sky: Sky.Sky): Sky.Sky
	local known = nights[sky]
	if known then
		return known
	end
	local made: Sky.Sky
	if sky.night then
		made = Sky[sky.night]
	else
		made = table.clone(Sky.night)
		made.particles, made.lightning = sky.particles, sky.lightning
	end
	nights[sky] = made
	return made
end

-- `key` is a Config/Events sky key, or nil for an ordinary day.
local dark = false
function Weather.set(key: string?, night: boolean?)
	local sky = Sky[key or "sunny"] or Sky.sunny
	if night then
		sky = nightOf(sky)
	end
	if sky ~= current then
		local turning = (night == true) ~= dark
		dark = night == true
		current = sky
		apply(sky, if turning then NIGHTFALL else BLEND)
		dress(sky.particles)
	end
end
function Weather.current(): Sky.Sky
	return current
end

-- For a place of its own, like the burrow of a game: its light at once, no weather, and darkness from `near` to `far`
-- studs. The yard's weather goes on unseen; nil brings it back as it is by then.
local clear = { color = Color3.new(), near = 0, far = 100000 }
function Weather.lend(sky: Sky.Sky?, dark: Color3?, near: number?, far: number?)
	if not air then
		return
	elseif sky then
		if not lent then
			clear = { color = Lighting.FogColor, near = Lighting.FogStart, far = Lighting.FogEnd }
			for _, e in emitters do
				e.Enabled = false
				e:Clear()
			end
			lent = true
			(air :: any).Parent = nil -- while there is an Atmosphere, Roblox leaves out the fog
			apply(sky, INSTANT, true)
		end
		Lighting.FogColor = dark or Color3.new()
		Lighting.FogStart, Lighting.FogEnd = near or 60, far or 100
	elseif lent then
		lent = false
		Lighting.FogColor, Lighting.FogStart, Lighting.FogEnd = clear.color, clear.near, clear.far
		air.Parent = Lighting
		apply(current, INSTANT)
		dress(current.particles)
	end
end

-- Clouds are ordinary parts of the yard, so they arrive with it.
function Weather.addClouds(model: Instance)
	local function add(child: Instance)
		if child.Name == "Cloud" then
			local part = child :: BasePart
			part.Color = current.cloud
			table.insert(clouds, part)
		end
	end
	model.DescendantAdded:Connect(add)
	for _, child in model:GetDescendants() do
		add(child)
	end
end

function Weather.setLowDetail(on: boolean)
	if lowDetail ~= on then
		lowDetail = on
		dress(current.particles)
	end
end

function Weather.Start(parent: Instance)
	air = Instance.new("Atmosphere")
	air.Offset = 0.1
	air.Parent = Lighting
	grade = Instance.new("ColorCorrectionEffect")
	grade.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.35
	bloom.Size = 20
	bloom.Threshold = 1.6
	bloom.Parent = Lighting
	host = Kit.block(
		parent,
		CFrame.new(),
		V(110, 0.5, 110),
		{ transparency = 1, shadow = false, name = "Weather" }
	)
	apply(current, 0)
	dress(current.particles)
	RunService.PreRender:Connect(function()
		local camera = Workspace.CurrentCamera :: Camera
		local look = camera.CFrame.LookVector
		-- a little ahead of the camera, where the particles will actually be seen
		host.CFrame = offset + camera.CFrame.Position + V(look.X, 0, look.Z) * 30
	end)
	task.spawn(function()
		local rng = Random.new()
		while true do
			task.wait(rng:NextNumber(9, 22))
			-- one soft swell, never a strobe
			if current.lightning and not lent and not GuiService.ReducedMotionEnabled then
				glide(grade, 0.12, { Brightness = 0.16 })
				task.wait(0.14)
				glide(grade, 0.7, { Brightness = 0 })
			end
		end
	end)
end
return Weather
