--!strict
-- The film of a prestige: the colony turns to gold, dissolves into motes that spiral up over its mound, a star bursts, a
-- wave of light runs over the empty yard, and a small new mound with the level's number stands on the old one.
-- It is all made here, on the player's own device; the server has long moved on.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage.Shared
local Client = script.Parent.Parent
local Game = require(Shared.Config.Game)
local Kit = require(Shared.Models.Kit)
local Icons = require(Client.UI.Icons)

local PrestigeFilm = {}
PrestigeFilm.LENGTH = 8.4

local GOLD, PALE, WARM = Kit.rgb(255, 196, 62), Kit.rgb(255, 236, 170), Kit.rgb(255, 150, 40)
local DUSK = Kit.rgb(214, 176, 138) -- the day dims, so that the gold shines
local MOUND = Vector3.new(0, 0, Game.PLOT_TILES * Game.TILE / 2 + 46) -- Models/World/Ground puts it there
local TOP = 34 -- its height
local STAR = Vector3.new(0, 74, 0) -- where the motes gather, from the foot of the mound
local BURST = 4.5
local MELT, LAST = 0.9, 2.9 -- when the first and the last building goes
local GILD = 0.45 -- seconds a building is gold before it goes
local SHRINK = 0.22
local MOTE_LIFE = 1.55 -- seconds from its building to the star
local TURNS = 1.6
local SPARKS, FALL = 1.7, 34 -- seconds the burst throws motes about, and how fast they fall
local MODELS, MODELS_LOW = 44, 14 -- copies of buildings; the others only leave motes
local MOTES, MOTES_LOW = 150, 60
local WAVE = { reach = 480, seconds = 1.3 }
local NEW_SCALE = 8.5 -- of the new mound
local BURIED = CFrame.new(0, -80, 0) -- where motes wait

-- One building as it stood: its model may be nil if it was too far away to have one.
export type Ghost = { cframe: CFrame, model: Model? }

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

---------------------------------------------------------------- the camera

type Key = { t: number, at: Vector3, look: Vector3, fov: number }
local KEYS: { Key } = {
	{ t = 0, at = Vector3.new(-92, 58, -168), look = Vector3.new(0, 2, 6), fov = 58 },
	{ t = 1.6, at = Vector3.new(-54, 44, -128), look = Vector3.new(2, 8, 34), fov = 62 },
	{ t = 3.1, at = Vector3.new(24, 26, -46), look = Vector3.new(0, 40, 118), fov = 72 },
	{ t = BURST, at = Vector3.new(38, 26, 40), look = MOUND + Vector3.new(0, 60, 0), fov = 78 },
	{ t = 5.6, at = Vector3.new(14, 50, 58), look = MOUND + Vector3.new(0, 43, 0), fov = 60 },
	{ t = 7.0, at = Vector3.new(-4, 47, 50), look = MOUND + Vector3.new(0, 43, 0), fov = 58 },
}

local function spline(a: Vector3, b: Vector3, c: Vector3, d: Vector3, u: number): Vector3
	return (b * 2 + (c - a) * u + (a * 2 - b * 5 + c * 4 - d) * u * u + (b * 3 - a - c * 3 + d) * u ^ 3) * 0.5
end

-- Where the camera is `t` seconds in. `home` is the view the film ends on, in world space.
function PrestigeFilm.view(plot: CFrame, home: CFrame, homeFov: number, t: number): (CFrame, number)
	local n = #KEYS
	if t >= KEYS[n].t then
		local last = KEYS[n]
		local k = smooth((t - last.t) / (PrestigeFilm.LENGTH - last.t))
		return (plot * CFrame.lookAt(last.at, last.look)):Lerp(home, k), last.fov + (homeFov - last.fov) * k
	end
	local i = 1
	while i < n - 1 and t >= KEYS[i + 1].t do
		i += 1
	end
	local a, b = KEYS[i], KEYS[i + 1]
	local before, after = KEYS[math.max(1, i - 1)], KEYS[math.min(n, i + 2)]
	local u = math.clamp((t - a.t) / (b.t - a.t), 0, 1)
	local at, look =
		spline(before.at, a.at, b.at, after.at, u), spline(before.look, a.look, b.look, after.look, u)
	return plot * CFrame.lookAt(at, look), a.fov + (b.fov - a.fov) * u
end

---------------------------------------------------------------- the number

-- Rows from the top, three dots wide
local DIGITS: { [string]: { string } } = {
	["0"] = { "###", "#.#", "#.#", "#.#", "###" },
	["1"] = { ".#.", "##.", ".#.", ".#.", "###" },
	["2"] = { "###", "..#", "###", "#..", "###" },
	["3"] = { "###", "..#", ".##", "..#", "###" },
	["4"] = { "#.#", "#.#", "###", "..#", "..#" },
	["5"] = { "###", "#..", "###", "..#", "###" },
	["6"] = { "###", "#..", "###", "#.#", "###" },
	["7"] = { "###", "..#", ".#.", ".#.", ".#." },
	["8"] = { "###", "#.#", "###", "#.#", "###" },
	["9"] = { "###", "#.#", "###", "..#", "###" },
}
-- Golden blocks with a dark back, facing -z, its middle at the origin.
local function number(value: number): Model
	local m = Kit.model("Number")
	local text = tostring(value)
	local wide = #text * 4 - 1
	for i = 1, #text do
		for row, dots in DIGITS[text:sub(i, i)] do
			for column = 1, 3 do
				if dots:sub(column, column) == "#" then
					local at = CFrame.new(wide / 2 - 0.5 - (i - 1) * 4 - (column - 1), 3 - row, 0)
					Kit.block(m, at, Vector3.new(1.02, 1.02, 0.8), {
						color = PALE,
						material = Enum.Material.Neon,
						shadow = false,
					})
					Kit.block(
						m,
						at * CFrame.new(0, 0, 0.55),
						Vector3.new(1.5, 1.5, 0.5),
						{ color = Kit.rgb(120, 58, 16), shadow = false }
					)
				end
			end
		end
	end
	return m
end

---------------------------------------------------------------- what happens

type Melting = { model: Model?, parts: { BasePart }, at: number, gold: boolean, gone: boolean }
type Mote = { part: BasePart, from: Vector3, at: number, radius: number, angle: number, spin: number }

local function light(parent: Instance, cf: CFrame, height: number, wide: number, color: Color3): Part
	local part = Kit.cylinder(
		parent,
		cf,
		height,
		wide,
		{ color = color, material = Enum.Material.Neon, transparency = 1, shadow = false }
	)
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	return part
end

-- Builds the stage around the plot and returns what plays it. `ghosts` = the yard as it was.
function PrestigeFilm.stage(
	plot: CFrame,
	ghosts: { Ghost },
	level: number,
	parent: Instance,
	low: boolean
): (number) -> ()
	local rng = Random.new(level)
	local mound = plot * CFrame.new(MOUND)
	local center = MOUND + STAR
	local function far(g: Ghost): number
		return (plot:PointToObjectSpace(g.cframe.Position) - MOUND).Magnitude
	end
	table.sort(ghosts, function(a, b)
		return far(a) > far(b)
	end)

	local melting: { Melting } = {}
	local motes: { Mote } = {}
	local total = if low then MOTES_LOW else MOTES
	local sources = math.max(1, #ghosts)
	for i = 1, sources do
		local ghost = ghosts[i]
		local at = MELT + (LAST - MELT) * (i - 1) / sources
		local from = if ghost
			then plot:PointToObjectSpace(ghost.cframe.Position)
			else Vector3.new(rng:NextNumber(-60, 60), 2, rng:NextNumber(-60, 60))
		local model = ghost and ghost.model
		if model then
			local parts: { BasePart } = {}
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(parts, d :: BasePart)
				end
			end
			model.Parent = parent
			table.insert(melting, { model = model, parts = parts, at = at, gold = false, gone = false })
		end
		for _ = 1, math.ceil(total / sources) do
			local size = rng:NextNumber(1.3, 3.2)
			local start = from
				+ Vector3.new(rng:NextNumber(-5, 5), rng:NextNumber(1, 9), rng:NextNumber(-5, 5))
			local flat = Vector3.new(start.X - center.X, 0, start.Z - center.Z)
			table.insert(motes, {
				part = Kit.block(parent, BURIED, Vector3.one * size, {
					color = if rng:NextNumber() < 0.65 then GOLD else PALE,
					material = Enum.Material.Neon,
					shadow = false,
				}) :: BasePart,
				from = start,
				at = at + rng:NextNumber(0, 0.4),
				radius = flat.Magnitude,
				angle = math.atan2(flat.Z, flat.X),
				spin = rng:NextNumber(-3, 3),
			})
		end
	end

	-- the mound glows
	local ground = light(parent, mound * CFrame.new(0, 1.2, 0), 1.6, 136, WARM)
	local pillar = light(parent, mound * CFrame.new(0, TOP + 60, 0), 130, 12, PALE)
	local beam = light(parent, mound * CFrame.new(0, TOP + 60, 0), 130, 30, GOLD)
	local glow = Kit.light(pillar, GOLD, 60, 0)
	local star = Kit.ball(parent, plot * CFrame.new(center), 1, {
		color = PALE,
		material = Enum.Material.Neon,
		shadow = false,
	})
	local halo = Kit.ball(parent, plot * CFrame.new(center), 1, {
		color = GOLD,
		material = Enum.Material.Neon,
		transparency = 1,
		shadow = false,
	})
	local wave = light(parent, mound * CFrame.new(0, 2, 0), 1.4, 1, PALE)

	-- the new one, with its number
	local fresh = Kit.model("NewMound")
	local small = Icons.model("prestige")
	for _, d in small:GetDescendants() do
		if d:IsA("BasePart") and (d :: BasePart).Position.Y > 0 then -- its star
			(d :: BasePart).Material, (d :: BasePart).Color = Enum.Material.Neon, GOLD
		end
	end
	small.Parent = fresh
	local sign = number(level)
	sign:PivotTo(CFrame.new(0, -1.05, -2.1))
	sign:ScaleTo(0.24)
	sign.Parent = fresh
	fresh.WorldPivot = CFrame.new(0, -1.7, 0)
	local freshAt = mound * CFrame.new(0, TOP - 0.4, 0)
	local risen = 0

	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "PrestigeFilm"
	tint.Parent = Lighting
	parent.Destroying:Connect(function()
		tint:Destroy()
	end)

	local parts: { BasePart }, frames: { CFrame } = {}, {}
	return function(t: number)
		for _, m in melting do
			if not m.gold and t >= m.at - GILD then
				m.gold = true
				for i, part in m.parts do
					part.Color = if i % 4 == 0 then PALE else GOLD
					part.Material = Enum.Material.Neon
				end
			end
			if m.model and not m.gone and t >= m.at then
				local k = (t - m.at) / SHRINK
				if k >= 1 then
					m.gone = true
					m.model:Destroy()
				else
					m.model:ScaleTo(1 - 0.92 * k)
				end
			end
		end

		table.clear(parts)
		table.clear(frames)
		for _, mote in motes do
			local u = (t - mote.at) / MOTE_LIFE
			local cf = BURIED
			if u > 0 and u < 1 then
				local pull = 1 - smooth(u)
				local angle = mote.angle + u * u * TURNS * 2 * math.pi
				local radius = mote.radius * pull
				local y = mote.from.Y + (center.Y - mote.from.Y) * (u ^ 1.7) + math.sin(u * math.pi) * 8
				cf = plot
					* CFrame.new(center.X + math.cos(angle) * radius, y, center.Z + math.sin(angle) * radius)
					* CFrame.Angles(t * mote.spin, t * mote.spin * 1.4, 0)
			end
			local thrown = t - BURST
			if thrown > 0 and thrown < SPARKS then -- the star has thrown them out again
				local away = CFrame.Angles(0, mote.angle * 7, mote.spin * 0.45) * Vector3.new(52, 0, 0)
				local out = 1 - (1 - thrown / SPARKS) ^ 2
				cf = plot
					* CFrame.new(center + away * out - Vector3.new(0, FALL * thrown * thrown * 0.6, 0))
					* CFrame.Angles(t * mote.spin, t * mote.spin * 1.4, 0)
			end
			if cf ~= mote.part.CFrame then
				table.insert(parts, mote.part)
				table.insert(frames, cf)
			end
		end
		Workspace:BulkMoveTo(parts :: { any }, frames, Enum.BulkMoveMode.FireCFrameChanged)

		local rise = smooth(t / 1.6)
		local fade = 1 - smooth((t - BURST) / 0.9)
		local throb = math.sin(t * 5) * 0.05
		ground.Transparency = 1 - (0.5 + throb) * rise * fade
		local up = smooth((t - 0.5) / 1.2) * fade
		pillar.Transparency = 1 - (0.6 + throb) * up
		beam.Transparency = 1 - (0.28 + throb) * up
		glow.Brightness = 3 * rise * fade
		-- the star grows with every mote and bursts
		local gather = smooth((t - MELT - 1) / (BURST - MELT - 1))
		local burst = math.clamp((t - BURST) / 0.35, 0, 1)
		star.Size = Vector3.one * math.max(0.05, 17 * gather * (1 + burst * 1.6))
		star.Transparency = if gather <= 0 then 1 else burst
		halo.Size = Vector3.one * math.max(0.05, 27 * gather * (1 + burst * 2.2 + throb))
		halo.Transparency = 1 - 0.35 * gather * (1 - burst)
		local run = math.clamp((t - BURST) / WAVE.seconds, 0, 1)
		local across = 1 + WAVE.reach * (1 - (1 - run) ^ 2)
		wave.Size = Vector3.new(1.4, across, across)
		wave.Transparency = if t < BURST then 1 else 0.35 + 0.65 * run
		tint.TintColor = Color3.new(1, 1, 1):Lerp(DUSK, rise * fade)
		tint.Contrast = 0.16 * rise * fade
		tint.Brightness = 0.55 * (if t < BURST then 0 else (1 - math.min(1, (t - BURST) / 0.6)) ^ 2)

		if t >= BURST then
			local u = math.min(1, (t - BURST) / 0.8)
			local grown = 1 + 2.7 * (u - 1) ^ 3 + 1.7 * (u - 1) ^ 2 -- a little past its size and back
			if grown ~= risen then
				risen = grown
				fresh:ScaleTo(math.max(0.05, NEW_SCALE * grown))
				fresh:PivotTo(freshAt)
				fresh.Parent = parent
			end
		end
	end
end

-- Copies of the buildings that stand there now, at most as many as the device carries.
function PrestigeFilm.ghosts(
	views: { [string]: { cframe: CFrame, model: Model?, half: number } },
	low: boolean
): { Ghost }
	local list = {}
	for _, v in views do
		table.insert(list, v)
	end
	table.sort(list, function(a, b)
		return a.half > b.half
	end)
	local out: { Ghost } = {}
	for i, v in list do
		local copy: Model? = nil
		if v.model and i <= (if low then MODELS_LOW else MODELS) then
			copy = v.model:Clone() :: Model
			for _, d in (copy :: Model):GetDescendants() do
				if d:IsA("BasePart") then
					(d :: BasePart).CanCollide, (d :: BasePart).CanQuery = false, false
				elseif
					d:IsA("Light")
					or d:IsA("ParticleEmitter")
					or d:IsA("Highlight")
					or d:IsA("BillboardGui")
				then
					d:Destroy()
				end
			end
		end
		table.insert(out, { cframe = v.cframe, model = copy })
	end
	return out
end
return PrestigeFilm
