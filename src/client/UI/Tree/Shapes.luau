--!strict
-- Chamber plates, a shape for each nest. Nothing in the tree may be turned, because Roblox does not clip turned things,
-- so a blossom is built of squares, and slanted edges are squares with half of them faded away by a gradient.
local Theme = require(script.Parent.Parent.Theme)
local Ui = require(script.Parent.Parent.Ui)

export type Plate = { root: Frame, paint: (Color3, Color3) -> () } -- lit from above: light, then face colour

local HALVED = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.495, 1),
	NumberSequenceKeypoint.new(0.505, 0),
	NumberSequenceKeypoint.new(1, 0),
})
-- A right-angled corner at (x, y) of a square of `size`; `turn` says which half is left: 45 lower right, 135 lower left,
-- 225 upper left, 315 upper right. `shade` darkens it, for the side away from the light.
local function corner(
	parent: Instance,
	x: number,
	y: number,
	size: number,
	turn: number,
	shade: number?
): Frame
	local g = Instance.new("UIGradient")
	if shade then
		g.Color = ColorSequence.new(Color3.new(shade, shade, shade))
	end
	g.Rotation = turn
	g.Transparency = HALVED
	return Ui.frame({
		Position = UDim2.new(0.5, x, 0.5, y),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = Theme.white,
		Parent = parent,
	}, { g })
end
local function disc(parent: Instance, x: number, y: number, d: number): Frame
	return Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, x, 0.5, y),
		Size = UDim2.fromOffset(d, d),
		BackgroundColor3 = Theme.white,
		Parent = parent,
	}, { Ui.round() })
end

-- A square with its corners cut off, `d` across.
local function cut(parent: Instance, x: number, y: number, d: number): (Frame, Frame)
	local slab = Ui.slab(Theme.white, math.floor(d * 0.17))
	local holder = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, x, 0.5, y),
		Size = UDim2.fromOffset(d, d),
		Parent = parent,
	}, { slab })
	return holder, slab
end
local function block(parent: Instance, x: number, y: number, d: number): Frame
	return Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, x, 0.5, y),
		Size = UDim2.fromOffset(d, d),
		BackgroundColor3 = Theme.white,
		Parent = parent,
	})
end

type Pieces = { upper: { Frame }, lower: { Frame }, middle: Frame? } -- `middle` has the light colour too

-- `r` is the chamber's radius and `grow` is added all round, for an outline.
local draw: { [string]: (Frame, number, boolean, number) -> Pieces } = {
	-- a blossom: petals round a disc
	bloom = function(root, r, big, grow)
		local out: Pieces = { upper = {}, lower = {} }
		local petals = if big then 8 else 6
		local reach, d = r * (if big then 0.78 else 0.72), r * (if big then 0.56 else 0.68)
		for i = 1, petals do
			local a = (i - (if big then 1 else 0.5)) / petals * 2 * math.pi
			local y = math.sin(a)
			table.insert(
				if y < -0.1 then out.upper else out.lower,
				block(root, math.cos(a) * reach, y * reach, d + grow * 2)
			)
		end
		if grow == 0 then
			out.middle = block(root, 0, 0, r * 1.3)
		end
		return out
	end,
	-- a flint blade: four facets, and a square behind them for the grand ones
	blade = function(root, r, big, grow)
		local out: Pieces = { upper = {}, lower = {} }
		if big then
			local half = r * 0.86 + grow
			table.insert(
				out.lower,
				Ui.frame({
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(half * 2, half * 2),
					BackgroundColor3 = Theme.white,
					Parent = root,
				})
			)
		end
		local s = r * (if big then 1.22 else 1.24) + grow * 1.4
		table.insert(out.upper, corner(root, -s, -s, s, 45))
		table.insert(out.upper, corner(root, 0, -s, s, 135, 0.84))
		table.insert(out.lower, corner(root, 0, 0, s, 225, 0.72))
		table.insert(out.lower, corner(root, -s, 0, s, 315))
		return out
	end,
	-- a cell of the comb, pointed left and right; the grand ones wear a crown
	cell = function(root, r, big, grow)
		local out: Pieces = { upper = {}, lower = {} }
		local half, tall = r * 0.52 + grow * 0.4, r * 0.94 + grow
		if big then
			for i = -1, 1 do
				table.insert(
					out.upper,
					block(root, i * r * 0.44, -tall + grow - (if i == 0 then 5 else 0), r * 0.34 + grow * 2)
				)
			end
		end
		table.insert(out.upper, corner(root, -half - tall, -tall, tall, 45))
		table.insert(out.upper, corner(root, half, -tall, tall, 135))
		table.insert(out.lower, corner(root, half, 0, tall, 225))
		table.insert(out.lower, corner(root, -half - tall, 0, tall, 315))
		for i, list in { out.upper, out.lower } do
			table.insert(
				list,
				Ui.frame({
					Position = UDim2.new(0.5, -half - 1, 0.5, if i == 1 then -tall else 0),
					Size = UDim2.fromOffset(half * 2 + 2, tall),
					BackgroundColor3 = Theme.white,
					Parent = root,
				})
			)
		end
		return out
	end,
}

local Shapes = {}
function Shapes.plate(kind: string, radius: number, big: boolean, grow: number, props: Ui.Props?): Plate
	local root = Ui.frame({ Size = UDim2.fromScale(1, 1) })
	local pieces = draw[kind](root, radius, big, grow)
	Ui.apply(root, props)
	return {
		root = root,
		paint = function(light: Color3, face: Color3)
			for _, f in pieces.upper do
				f.BackgroundColor3 = light
			end
			for _, f in pieces.lower do
				f.BackgroundColor3 = face
			end
			if pieces.middle then
				pieces.middle.BackgroundColor3 = light
			end
		end,
	}
end
Shapes.disc = disc -- for light only
Shapes.cut = cut
Shapes.block = block
return Shapes
