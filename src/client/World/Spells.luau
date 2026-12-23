--!strict
-- What the night hunters do to others, worn by whoever is under it: a web over its back, a bubble of moonlight, or the
-- violet sparks of a creature that fights on after its death. Parts are pooled and move with the frame's other moves.
export type Kind = "web" | "shield" | "raised"
export type Spell = { kind: Kind, size: number, parts: { Part } }

local Spells = {}

local PARK = CFrame.new(0, 9000, 0)
local LIMIT = 40 -- idle ones kept per kind
local FLAT = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder lies along X
local CORNER = CFrame.Angles(math.atan(math.sqrt(0.5)), 0, 0) * CFrame.Angles(0, 0, math.pi / 4)
local SILK, MOON, VENOM =
	Color3.fromRGB(250, 246, 236), Color3.fromRGB(150, 190, 255), Color3.fromRGB(204, 96, 255)
local idle: { [Kind]: { Spell } } = { web = {}, shield = {}, raised = {} }

type Style = { shape: Enum.PartType, color: Color3, clear: number, neon: boolean?, size: Vector3 } -- size per stud of the creature's radius
local BLOCK, BALL, DISC = Enum.PartType.Block, Enum.PartType.Ball, Enum.PartType.Cylinder
local strand: Style = { shape = BLOCK, color = SILK, clear = 0, size = Vector3.new(0.14, 0.14, 3.6) }
local over: Style = { shape = BLOCK, color = SILK, clear = 0, size = Vector3.new(0.16, 0.16, 2.1) }
local spark: Style = { shape = BLOCK, color = VENOM, clear = 0, neon = true, size = Vector3.one * 0.34 }
local styles = {
	web = {
		{ shape = DISC, color = SILK, clear = 0.45, size = Vector3.new(0.05, 3, 3) } :: Style,
		strand,
		strand,
		strand,
		over,
		over,
		over,
		over,
	},
	shield = { { shape = BALL, color = MOON, clear = 0.74, neon = true, size = Vector3.one * 3.2 } :: Style },
	raised = {
		{ shape = DISC, color = VENOM, clear = 0.45, neon = true, size = Vector3.new(0.05, 3.7, 3.7) } :: Style,
		spark,
		spark,
		spark,
	},
} :: { [Kind]: { Style } }

local function make(style: Style, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = "Spell"
	p.Shape = style.shape
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = if style.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.Color = style.color
	p.Transparency = style.clear
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.CFrame = PARK
	p.Parent = parent
	return p
end

function Spells.take(kind: Kind, radius: number, parent: Instance): Spell
	local spell = table.remove(idle[kind])
	if not spell then
		local made: { Part } = {}
		for _, style in styles[kind] do
			table.insert(made, make(style, parent))
		end
		spell = { kind = kind, size = 0, parts = made }
	end
	local s = spell :: Spell
	if s.size ~= radius then
		s.size = radius
		for i, style in styles[kind] do
			local full = style.size * radius
			s.parts[i].Size = if style.shape == DISC then Vector3.new(0.06, full.Y, full.Z) else full
		end
	end
	return s
end

function Spells.put(spell: Spell, parts: { BasePart }, frames: { CFrame })
	local list = idle[spell.kind]
	local keep = #list < LIMIT
	for _, part in spell.parts do
		if keep then
			table.insert(parts, part)
			table.insert(frames, PARK)
		else
			part:Destroy()
		end
	end
	if keep then
		table.insert(list, spell)
	end
end

function Spells.place(
	spell: Spell,
	at: Vector3,
	height: number,
	now: number,
	nid: number,
	parts: { BasePart },
	frames: { CFrame }
)
	local r = spell.size
	table.move(spell.parts, 1, #spell.parts, #parts + 1, parts :: any)
	local ground = CFrame.new(at.X, 0.8 + nid % 16 * 0.008, at.Z) -- just over the discs of the sides
	if spell.kind == "web" then
		local turned = ground * CFrame.Angles(0, nid * 1.3, 0)
		table.insert(frames, turned * FLAT)
		for i = 0, 2 do
			table.insert(frames, turned * CFrame.Angles(0, i * math.pi / 3, 0) * CFrame.new(0, 0.06, 0))
		end
		-- four strands meet over its back and shake while it pulls
		local pull = 1 + 0.06 * math.sin(now * 23 + nid)
		local top = CFrame.new(at.X, at.Y + math.min(height, 2.2 * r) * pull + 0.1, at.Z)
		for i = 0, 3 do
			local way = top
				* CFrame.Angles(0, nid * 1.3 + i * math.pi / 2 + 0.5, 0)
				* CFrame.Angles(-0.85, 0, 0)
			table.insert(frames, way * CFrame.new(0, 0, -r))
		end
	elseif spell.kind == "shield" then
		table.insert(
			frames,
			CFrame.new(at.X, at.Y + height * 0.45 + 0.04 * r * math.sin(now * 5 + nid), at.Z)
		)
	else
		table.insert(frames, ground * FLAT)
		for i = 0, 2 do
			local a = now * 2.6 + nid + i * 2 * math.pi / 3
			local up = at.Y + height * 0.6 + 0.35 * r * math.sin(now * 3.4 + i * 2)
			table.insert(
				frames,
				CFrame.new(at.X + math.cos(a) * r * 1.5, up, at.Z + math.sin(a) * r * 1.5)
					* CFrame.Angles(0, a * 2, 0)
					* CORNER
			)
		end
	end
end

return Spells
