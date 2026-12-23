--!strict
-- Short-lived flying, bursting and fading parts on fixed paths. Parts are pooled by shape and moved in one batch.
local Workspace = game:GetService("Workspace")

export type Shape = "ball" | "block" | "cylinder"
export type Style = {
	shape: Shape,
	size: Vector3,
	color: Color3,
	neon: boolean?,
	transparency: number?,
}
type Item = {
	part: Part,
	shape: Shape,
	born: number,
	life: number,
	path: (number) -> CFrame, -- by age, 0..1
	grow: ((number) -> Vector3)?, -- size by age
	fadeFrom: number?, -- starting transparency; fades to 1
	done: (() -> ())?,
}

local LIMIT = 140
local PARK = CFrame.new(0, 9000, 0)
local Movers = {}
local parent: Instance
local active: { Item } = {}
local free: { [string]: { Part } } = { ball = {}, block = {}, cylinder = {} }
local parts: { BasePart } = {}
local frames: { CFrame } = {}

function Movers.Init(folder: Instance)
	parent = folder
end
function Movers.count(): number
	return #active
end

local shapes = { ball = Enum.PartType.Ball, block = Enum.PartType.Block, cylinder = Enum.PartType.Cylinder }
local function take(style: Style): Part
	local part = table.remove(free[style.shape])
	if not part then
		local made = Instance.new("Part")
		made.Name = "Fx"
		made.Shape = shapes[style.shape]
		made.Anchored = true
		made.CanCollide = false
		made.CanQuery = false
		made.CanTouch = false
		made.CastShadow = false
		made.TopSurface = Enum.SurfaceType.Smooth
		made.BottomSurface = Enum.SurfaceType.Smooth
		made.CFrame = PARK
		made.Parent = parent
		part = made
	end
	local p = part :: Part
	p.Size = style.size
	p.Color = style.color
	p.Material = if style.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Transparency = style.transparency or 0
	return p
end

local function start(
	style: Style,
	delay: number,
	life: number,
	path: (number) -> CFrame,
	grow: ((number) -> Vector3)?,
	fade: boolean?,
	done: (() -> ())?
)
	if #active >= LIMIT then
		if done then
			done()
		end
		return
	end
	table.insert(active, {
		part = take(style),
		shape = style.shape,
		born = os.clock() + delay,
		life = life,
		path = path,
		grow = grow,
		fadeFrom = if fade then style.transparency or 0 else nil,
		done = done,
	})
end

-- A shot from a to b; `height` is how far the arc rises above the straight line.
function Movers.throw(
	style: Style,
	a: Vector3,
	b: Vector3,
	height: number,
	speed: number,
	delay: number,
	landed: (() -> ())?
)
	local delta = b - a
	local life = math.clamp(delta.Magnitude / speed, 0.08, 1.2)
	start(style, delay, life, function(k: number): CFrame
		local at = a + delta * k + Vector3.new(0, 4 * height * k * (1 - k), 0)
		local heading = delta + Vector3.new(0, 4 * height * (1 - 2 * k), 0)
		return if heading.Magnitude > 0.01 then CFrame.lookAt(at, at + heading) else CFrame.new(at)
	end, nil, false, landed)
end

-- A crumb that pops out and falls, stopping on the ground.
function Movers.scatter(style: Style, from: Vector3, velocity: Vector3, life: number)
	local spin = velocity * 0.6
	local floor = math.min(style.size.Y / 2, from.Y)
	start(style, 0, life, function(k: number): CFrame
		local t = k * life
		local at = from + velocity * t + Vector3.new(0, -30 * t * t, 0)
		return CFrame.new(at.X, math.max(at.Y, floor), at.Z)
			* CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
	end, function(k: number): Vector3
		return style.size * math.min(1, (1 - k) * 3)
	end)
end

-- Flat disc growing along the ground.
function Movers.ring(
	at: Vector3,
	radius: number,
	color: Color3,
	life: number,
	delay: number,
	transparency: number
)
	local lying = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
	start(
		{
			shape = "cylinder",
			size = Vector3.new(0.2, 1, 1),
			color = color,
			neon = true,
			transparency = transparency,
		},
		delay,
		life,
		function(): CFrame
			return lying
		end,
		function(k: number): Vector3
			local d = 2 * radius * (1 - (1 - k) ^ 3) + 0.5
			return Vector3.new(0.2, d, d)
		end,
		true
	)
end

-- Something that lies on the ground for `life` seconds: a flat pool and a few puffs that wander over it.
function Movers.cloud(at: Vector3, radius: number, color: Color3, life: number, puffs: number)
	local function swell(
		k: number
	): number -- there at once, gone at once, so it never looks longer or shorter than it is
		return math.min(1, k * 12, (1 - k) * 8)
	end
	local lying = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
	start(
		{ shape = "cylinder", size = Vector3.new(0.2, 1, 1), color = color, neon = true, transparency = 0.55 },
		0,
		life,
		function(): CFrame
			return lying
		end,
		function(k: number): Vector3
			local d = 2 * radius * swell(k) + 0.1
			return Vector3.new(0.2, d, d)
		end
	)
	for i = 1, if #active < LIMIT * 0.6 then puffs else 0 do
		local turn, out, size = i * 2.4, radius * (0.35 + 0.4 * (i % 2)), radius * (0.32 + 0.07 * (i % 3))
		start(
			{ shape = "ball", size = Vector3.one, color = color, transparency = 0.5 },
			0,
			life,
			function(k: number): CFrame
				local a = turn + k * life * 0.5
				return CFrame.new(at)
					* CFrame.new(
						math.cos(a) * out,
						size * 0.4 + math.sin(k * life * 2 + i) * 0.5,
						math.sin(a) * out
					)
			end,
			function(k: number): Vector3
				return Vector3.one * math.max(0.1, size * swell(k))
			end
		)
	end
end

function Movers.flash(at: Vector3, size: number, color: Color3, life: number, delay: number)
	local still = CFrame.new(at)
	start(
		{ shape = "ball", size = Vector3.one, color = color, neon = true, transparency = 0.15 },
		delay,
		life,
		function(): CFrame
			return still
		end,
		function(k: number): Vector3
			return Vector3.one * size * (0.4 + 0.6 * k)
		end,
		true
	)
end

function Movers.beam(a: Vector3, b: Vector3, width: number, color: Color3, life: number, delay: number)
	local length = (b - a).Magnitude
	if length < 0.1 then
		return
	end
	local still = CFrame.lookAt((a + b) / 2, b)
	start(
		{
			shape = "block",
			size = Vector3.new(width, width, length),
			color = color,
			neon = true,
			transparency = 0.1,
		},
		delay,
		life,
		function(): CFrame
			return still
		end,
		function(k: number): Vector3
			return Vector3.new(width * (1 - k * 0.8), width * (1 - k * 0.8), length)
		end,
		true
	)
end

function Movers.step()
	local now = os.clock()
	for i = #active, 1, -1 do
		local item = active[i]
		local k = (now - item.born) / item.life
		if k < 0 then
			continue -- still parked, waiting for the strike
		end
		table.insert(parts, item.part)
		if k >= 1 then
			table.insert(frames, PARK)
			table.insert(free[item.shape], item.part)
			active[i] = active[#active]
			active[#active] = nil
			if item.done then
				item.done()
			end
			continue
		end
		table.insert(frames, item.path(k))
		if item.grow then
			item.part.Size = item.grow(k)
		end
		if item.fadeFrom then
			item.part.Transparency = item.fadeFrom + (1 - item.fadeFrom) * k * k
		end
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts :: any, frames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(parts)
		table.clear(frames)
	end
end
return Movers
