--!strict
-- A dug tunnel: square bites of earth, one after another along a curve, because Roblox does not clip turned things. It
-- fills with light when what it leads to is learned.
local Motion = require(script.Parent.Parent.Motion)
local Theme = require(script.Parent.Parent.Theme)
local Ui = require(script.Parent.Parent.Ui)
local Worlds = require(script.Parent.Worlds)

local WIDTH = 34
local RIM = 5
local WASH = 0.65 -- seconds the light takes to run through

export type Kind = "lit" | "used" | "dug" | "traced" -- learned, open, waiting, or only marked out by scouts
export type Tunnel = {
	points: { Vector2 }, -- from middle to middle
	low: Vector2, -- corners of the ground it covers
	high: Vector2,
	kind: Kind?,
	paint: (Kind) -> (),
	wash: (Kind, () -> ()) -> (), -- the same, running from the old chamber to the new one
	show: (number) -> (), -- the first share of it, 0..1
	see: (boolean) -> (),
	comet: (number) -> (), -- a drop of scent running through, by the clock
}

local Tunnel = {}
function Tunnel.new(
	ground: Frame,
	world: Worlds.World,
	points: { Vector2 },
	fromRadius: number,
	toRadius: number
): Tunnel
	local layers: { Frame } = {}
	for z, name in { "Rim", "Floor", "Scent" } do
		layers[z] = Ui.frame({ Name = name, ZIndex = z, Parent = ground })
	end
	local rims: { [number]: Frame }, floors: { Frame }, dots: { [number]: Frame } = {}, {}, {}
	local first, last = points[1], points[#points]
	local low, high = first:Min(last), first:Max(last)
	local function block(layer: Frame, at: Vector2): Frame
		return Ui.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(at.X, at.Y),
			BackgroundColor3 = Theme.ink,
			Parent = layer,
		})
	end
	for _, p in points do
		low, high = low:Min(p), high:Max(p)
		if (p - first).Magnitude < fromRadius * 0.66 or (p - last).Magnitude < toRadius * 0.6 then
			continue -- hidden under a chamber
		end
		table.insert(floors, block(layers[2], p))
	end
	local n = #floors
	local colors = {
		lit = world.floor:Lerp(world.tone.face, 0.55),
		used = world.floor,
		dug = world.dug,
		traced = world.dug:Lerp(world.trail, 0.16),
	}
	local shown, visible = n, true
	local self = {
		points = points,
		low = low - Vector2.new(WIDTH, WIDTH),
		high = high + Vector2.new(WIDTH, WIDTH),
		kind = nil,
	} :: Tunnel

	-- Rims and scent are made when a tunnel is really dug: most of a young tree is only marked out.
	local function bite(i: number, kind: Kind)
		local floor = floors[i]
		local uneven = (i * 7) % 5 - 2 -- ants do not dig with a ruler
		local d = if kind == "used" or kind == "lit"
			then WIDTH - 4 + uneven
			elseif kind == "dug" then WIDTH - 12 + uneven
			else 8
		floor.Size = UDim2.fromOffset(d, d)
		floor.BackgroundColor3 = colors[kind]
		if kind == "traced" then
			return
		end
		local rim: Frame = rims[i]
		if not rims[i] then
			rim = block(layers[1], Vector2.new(floor.Position.X.Offset, floor.Position.Y.Offset))
			rim.Visible = floor.Visible
			rims[i] = rim
		end
		rim.Size = UDim2.fromOffset(d + RIM * 2, d + RIM * 2)
		rim.BackgroundTransparency = 0
		if (kind == "used" or kind == "lit") and i % 3 == 2 and not dots[i] then
			local dot = block(layers[3], Vector2.new(floor.Position.X.Offset, floor.Position.Y.Offset))
			dot.Size = UDim2.fromOffset(7, 7)
			dot.BackgroundColor3 = world.trail
			dot.BackgroundTransparency = 0.25
			dot.Visible = floor.Visible
			dots[i] = dot
		end
	end
	function self.paint(kind)
		if kind ~= self.kind then
			self.kind = kind
			for i = 1, n do
				bite(i, kind)
			end
		end
	end
	function self.wash(kind, arrived)
		if Motion.still() or not visible then
			self.paint(kind)
			arrived()
			return
		end
		self.kind = kind
		local front, age = 0, 0
		Motion.run(layers[1], function(dt)
			age += dt / WASH
			local upTo = math.min(n, math.floor(age * n))
			while front < upTo do
				front += 1
				bite(front, self.kind :: Kind)
				floors[front].BackgroundColor3 = Theme.light
				if front > 3 then
					bite(front - 3, self.kind :: Kind)
				end
			end
			return age >= 1
		end, function()
			for i = 1, n do
				bite(i, self.kind :: Kind)
			end
			arrived()
		end)
	end
	function self.show(share)
		local upTo = math.floor(math.clamp(share, 0, 1) * n + 0.5)
		local from, to = math.min(shown, upTo) + 1, math.max(shown, upTo)
		for i = from, to do
			local on = i <= upTo
			for _, list in { floors, rims, dots } :: { { [number]: Frame } } do
				if list[i] then
					list[i].Visible = on
				end
			end
		end
		shown = upTo
	end
	function self.see(on)
		if on ~= visible then
			visible = on
			for _, layer in layers do
				layer.Visible = on
			end
		end
	end

	local drops: { Frame } = {}
	function self.comet(t)
		if #drops == 0 then
			for i, size in { 13, 10, 7 } do
				drops[i] = block(layers[3], first)
				drops[i].Size = UDim2.fromOffset(size, size)
				drops[i].BackgroundColor3 = world.trail:Lerp(Theme.white, if i == 1 then 0.6 else 0.1)
			end
		end
		local head = (t * 9 + first.X + last.Y) % (#points + 12)
		for i, drop in drops do
			local at = head - (i - 1) * 0.9
			local k = math.floor(at)
			local a, b = points[k + 1], points[k + 2]
			local on = at >= 0 and k + 2 <= #points
			if on then
				local p = a:Lerp(b, at - k)
				drop.Position = UDim2.fromOffset(p.X, p.Y)
			end
			if drop.Visible ~= on then
				drop.Visible = on
			end
		end
	end
	return self
end
return Tunnel
