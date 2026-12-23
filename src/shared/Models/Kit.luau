--!strict
-- Primitive helpers for every model built in code. Models are anchored parts under a Model whose pivot is the
-- ground centre, front facing -Z. No meshes, unions or uploaded assets, so everything works on a blank place.
local Kit = {}

-- "top": studs above, inlets below. "all" and "inlet" cover every side. For parts seen from near: one stud is one stud.
export type Studs = "top" | "all" | "inlet"
export type Look = {
	color: Color3?,
	material: Enum.Material?,
	transparency: number?,
	reflectance: number?,
	collide: boolean?, -- default false; give big solid shapes true
	shadow: boolean?, -- default true; switch off for tiny details
	name: string?,
	studs: Studs?, -- classic brick surface; these parts are always plastic, the one material it shows on
}

function Kit.rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
-- The same look in classic bricks.
function Kit.studded(look: Look, studs: Studs?): Look
	local copy = table.clone(look)
	copy.studs = studs or "top"
	return copy
end
-- amount > 0 lightens, < 0 darkens
function Kit.shade(color: Color3, amount: number): Color3
	return if amount >= 0
		then color:Lerp(Color3.new(1, 1, 1), amount)
		else color:Lerp(Color3.new(0, 0, 0), -amount)
end

function Kit.model(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.WorldPivot = CFrame.new()
	return m
end

local SMOOTH, STUDS, INLET = Enum.SurfaceType.Smooth, Enum.SurfaceType.Studs, Enum.SurfaceType.Inlet
local SURFACES = {
	top = { top = STUDS, side = SMOOTH, bottom = INLET },
	all = { top = STUDS, side = STUDS, bottom = STUDS },
	inlet = { top = INLET, side = INLET, bottom = INLET },
}

local function finish(part: BasePart, parent: Instance, cf: CFrame, look: Look?)
	local l: Look = look or {}
	part.Anchored = true
	part.CanCollide = l.collide or false
	part.CanQuery = l.collide or false
	part.CanTouch = false
	if l.studs then
		local around = SURFACES[l.studs]
		part.FrontSurface, part.BackSurface = around.side, around.side
		part.LeftSurface, part.RightSurface = around.side, around.side
		part.TopSurface, part.BottomSurface = around.top, around.bottom
	else
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
	end
	part.Material = if l.studs then Enum.Material.Plastic else l.material or Enum.Material.SmoothPlastic
	part.Color = l.color or Color3.new(0.6, 0.6, 0.6)
	part.Transparency = l.transparency or 0
	part.Reflectance = l.reflectance or 0
	part.CastShadow = if l.shadow == nil then true else l.shadow
	if l.name then
		part.Name = l.name
	end
	part.CFrame = cf
	part.Parent = parent
end

function Kit.block(parent: Instance, cf: CFrame, size: Vector3, look: Look?): Part
	local p = Instance.new("Part")
	p.Size = size
	finish(p, parent, cf, look)
	return p
end
function Kit.wedge(parent: Instance, cf: CFrame, size: Vector3, look: Look?): WedgePart
	local p = Instance.new("WedgePart")
	p.Size = size
	finish(p, parent, cf, look)
	return p
end
function Kit.ball(parent: Instance, cf: CFrame, diameter: number, look: Look?): Part
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.one * diameter
	finish(p, parent, cf, look)
	return p
end
-- Any-proportion ellipsoid. `size` is full width, height, depth.
function Kit.egg(parent: Instance, cf: CFrame, size: Vector3, look: Look?): Part
	local p = Instance.new("Part")
	p.Size = size
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	finish(p, parent, cf, look)
	return p
end
-- Upright cylinder: height along the CFrame's Y axis (Roblox cylinders run along X; this hides that).
function Kit.cylinder(parent: Instance, cf: CFrame, height: number, diameter: number, look: Look?): Part
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(height, diameter, diameter)
	finish(p, parent, cf * CFrame.Angles(0, 0, math.pi / 2), look)
	return p
end
-- Round bar between two points.
function Kit.limb(parent: Instance, a: Vector3, b: Vector3, diameter: number, look: Look?): Part
	local delta = b - a
	local mid = (a + b) / 2
	local up = delta.Unit
	local side = if math.abs(up.Y) > 0.99 then Vector3.xAxis else up:Cross(Vector3.yAxis).Unit
	return Kit.cylinder(parent, CFrame.fromMatrix(mid, side, up), delta.Magnitude, diameter, look)
end
-- Stepped cone/dome made of stacked cylinders; base at the CFrame origin, growing along Y.
-- profile(t) maps height 0..1 to a diameter; default is a straight cone.
function Kit.stack(
	parent: Instance,
	cf: CFrame,
	height: number,
	baseDiameter: number,
	topDiameter: number,
	steps: number,
	look: Look?,
	profile: ((number) -> number)?
)
	local h = height / steps
	for i = 0, steps - 1 do
		local t = if steps == 1 then 0 else i / (steps - 1)
		local d = if profile then profile(t) else baseDiameter + (topDiameter - baseDiameter) * t
		Kit.cylinder(parent, cf * CFrame.new(0, h * (i + 0.5), 0), h, d, look)
	end
end
function Kit.light(part: Instance, color: Color3, range: number, brightness: number): PointLight
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = part
	return l
end
-- Evenly spaced points on a circle: fn(index, CFrame at the rim facing outward)
function Kit.ring(cf: CFrame, count: number, radius: number, fn: (number, CFrame) -> ())
	for i = 1, count do
		fn(i, cf * CFrame.Angles(0, (i - 1) / count * 2 * math.pi, 0) * CFrame.new(0, 0, -radius))
	end
end
-- Deterministic random source so a model looks the same on every client and every build.
function Kit.random(key: string): Random
	local seed = 0
	for i = 1, #key do
		seed = (seed * 31 + string.byte(key, i)) % 1000003
	end
	return Random.new(seed)
end
return Kit
