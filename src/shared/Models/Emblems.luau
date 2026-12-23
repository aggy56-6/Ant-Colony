--!strict
-- The colony emblems from Config/Palette as chunky relief badges, 8 parts at most.
-- `cf` is the centre, facing -Z. They read from both sides, so a flag can wrap its cloth around one.
local Kit = require(script.Parent.Kit)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
type Draw = (pen: Pen) -> ()
-- Coordinates are fractions of the emblem size, origin in the centre.
type Pen = {
	oval: (x: number, y: number, w: number, h: number, tilt: number?, detail: boolean?) -> (),
	bar: (x: number, y: number, w: number, h: number, tilt: number?, detail: boolean?) -> (),
}

local draw: { [string]: Draw } = {}

function draw.mandible(p)
	p.oval(0, -0.3, 0.42, 0.32)
	for _, s in { -1, 1 } do
		p.oval(s * 0.24, -0.16, 0.24, 0.56, s * -0.8)
		p.oval(s * 0.38, 0.12, 0.21, 0.56, s * 0.08)
		p.oval(s * 0.24, 0.36, 0.16, 0.42, s * 0.8)
	end
end
function draw.leaf(p)
	p.oval(0.02, 0.08, 0.5, 0.86, -0.5)
	p.bar(-0.06, -0.06, 0.06, 0.86, -0.5, true)
	p.bar(0.08, 0.2, 0.05, 0.28, 0.35, true)
	p.bar(0.1, 0.06, 0.05, 0.28, -1.35, true)
end
function draw.drop(p)
	p.oval(0, -0.16, 0.66, 0.66)
	p.bar(0, 0.073, 0.34, 0.34, math.pi / 4)
	p.oval(0, 0.18, 0.3, 0.64)
	p.oval(-0.13, -0.2, 0.12, 0.26, 0.3, true)
end
function draw.crown(p)
	p.bar(0, -0.26, 0.9, 0.3)
	for _, x in { -0.3, 0, 0.3 } do
		p.oval(x * 1.12, 0.04, 0.23, if x == 0 then 0.8 else 0.64, x * -0.5)
	end
	for _, x in { -0.25, 0, 0.25 } do
		p.oval(x, -0.26, 0.13, 0.13, 0, true)
	end
end
function draw.sun(p)
	for i = 0, 3 do
		p.oval(0, 0, 0.2, 1, i * math.pi / 4)
	end
	p.oval(0, 0, 0.56, 0.56)
	p.oval(0, 0, 0.36, 0.36, 0, true)
end
function draw.moon(p)
	for i = -3, 3 do -- crescent: ovals along an arc, fattest in the middle
		local a = i * 0.42
		p.oval(0.16 - math.cos(a) * 0.4, math.sin(a) * 0.42, 0.34 - math.abs(i) * 0.06, 0.4, a)
	end
end
function draw.star(p)
	for i = 0, 4 do
		local a = i * 2 * math.pi / 5
		p.oval(-math.sin(a) * 0.23, math.cos(a) * 0.23 - 0.03, 0.27, 0.54, a)
	end
	p.oval(0, -0.03, 0.38, 0.38)
end
function draw.acorn(p)
	p.oval(0, -0.14, 0.56, 0.68)
	p.oval(0, -0.44, 0.12, 0.18)
	p.oval(0, 0.18, 0.76, 0.34, 0, true)
	p.bar(0.03, 0.4, 0.1, 0.24, -0.25, true)
end
function draw.eye(p)
	p.oval(0, 0, 1, 0.56)
	p.oval(0, 0, 0.44, 0.44, 0, true)
	p.oval(0, 0, 0.13, 0.34)
	for _, s in { -1, 0, 1 } do
		p.oval(s * 0.3, 0.37 - math.abs(s) * 0.07, 0.09, 0.24, s * -0.5)
	end
end
function draw.mushroom(p)
	p.bar(0, -0.26, 0.24, 0.42)
	p.oval(0, -0.44, 0.34, 0.16)
	p.oval(0, 0.12, 0.9, 0.56)
	p.oval(-0.22, 0.12, 0.17, 0.17, 0, true)
	p.oval(0.05, 0.24, 0.19, 0.17, 0, true)
	p.oval(0.27, 0.06, 0.14, 0.14, 0, true)
end

local Emblems = {}

function Emblems.build(parent: Instance, id: string, cf: CFrame, size: number, color: Color3): { BasePart }
	local parts: { BasePart } = {}
	local bright = color.R * 0.3 + color.G * 0.59 + color.B * 0.11
	local detail = Kit.shade(color, if bright > 0.4 then -0.4 else 0.55)
	local function pen(make: (Instance, CFrame, Vector3, Kit.Look?) -> Part, depth: number)
		return function(x: number, y: number, w: number, h: number, tilt: number?, isDetail: boolean?)
			-- each part a hair thicker than the last, so overlaps never flicker
			local thick = size * ((if isDetail then 0.17 else 0.12) + #parts * 0.003) * depth
			table.insert(
				parts,
				make(
					parent,
					cf * C(-x * size, y * size, 0) * A(0, 0, -(tilt or 0)),
					V(w * size, h * size, thick),
					{ color = if isDetail then detail else color, shadow = false, name = "Emblem" }
				)
			)
		end
	end
	local fn = draw[id] or draw.mandible
	fn({ oval = pen(Kit.egg, 1), bar = pen(Kit.block, 0.72) })
	return parts
end

return Emblems
