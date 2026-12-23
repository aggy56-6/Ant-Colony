--!strict
-- Shows whose soldiers are whose: a glowing disc on the ground in the side's colour, and over the player's own ones a
-- floating gem as well, so that it can be told without seeing the colour. Fliers get their disc on the ground below.
export type Side = "mine" | "ally" | "enemy"
export type Mark = { side: Side, size: number, disc: Part, gem: Part? }

local Sides = {
	colors = { -- all three stand out from grass, and from each other to colour-blind eyes
		mine = Color3.fromRGB(20, 110, 255),
		ally = Color3.fromRGB(255, 186, 0),
		enemy = Color3.fromRGB(235, 24, 24),
	} :: { [Side]: Color3 },
}

local PARK = CFrame.new(0, 9000, 0)
local LIMIT = 80 -- idle marks kept per side
local FLAT = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder lies along X
local CORNER = CFrame.Angles(math.atan(math.sqrt(0.5)), 0, 0) * CFrame.Angles(0, 0, math.pi / 4) -- a cube on its tip
local idle: { [Side]: { Mark } } = { mine = {}, ally = {}, enemy = {} }

local function part(name: string, side: Side, clear: number): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = Sides.colors[side]
	p.Transparency = clear
	p.CFrame = PARK
	return p
end

local function fit(mark: Mark, radius: number)
	if mark.size == radius then
		return
	end
	mark.size = radius
	local wide = radius * 3.1 + 1
	mark.disc.Size = Vector3.new(0.06, wide, wide)
	if mark.gem then
		local edge = math.clamp(radius * 0.6, 0.9, 2.8)
		mark.gem.Size = Vector3.new(edge, edge, edge)
	end
end

function Sides.take(side: Side, radius: number, parent: Instance): Mark
	local mark = table.remove(idle[side])
	if not mark then
		local disc = part("Side", side, 0.3)
		disc.Shape = Enum.PartType.Cylinder
		disc.Parent = parent
		local gem: Part? = nil
		if side == "mine" then
			local g = part("Gem", side, 0.05)
			g.Parent = parent
			gem = g
		end
		mark = { side = side, size = 0, disc = disc, gem = gem }
	end
	fit(mark :: Mark, radius)
	return mark :: Mark
end

-- Hands a mark back; its parts leave the scene with the frame's other moves.
function Sides.put(mark: Mark, parts: { BasePart }, frames: { CFrame })
	local list = idle[mark.side]
	if #list >= LIMIT then
		mark.disc:Destroy()
		if mark.gem then
			mark.gem:Destroy()
		end
		return
	end
	table.insert(list, mark)
	table.insert(parts, mark.disc)
	table.insert(frames, PARK)
	if mark.gem then
		table.insert(parts, mark.gem)
		table.insert(frames, PARK)
	end
end

function Sides.place(
	mark: Mark,
	at: Vector3,
	height: number,
	now: number,
	nid: number,
	parts: { BasePart },
	frames: { CFrame }
)
	-- over the Picnic's cloth and owned land; each a hair higher than the next, or the discs of a crowd would flicker through each other
	table.insert(parts, mark.disc)
	table.insert(frames, CFrame.new(at.X, 0.64 + nid % 16 * 0.008, at.Z) * FLAT)
	local gem = mark.gem
	if gem then
		local up = at.Y + height + 1.5 + gem.Size.Y + math.sin(now * 2.4 + nid) * 0.2
		table.insert(parts, gem)
		table.insert(frames, CFrame.new(at.X, up, at.Z) * CFrame.Angles(0, now * 1.6 + nid, 0) * CORNER)
	end
end

return Sides
