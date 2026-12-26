--!strict
-- What a chamber is built of. Nothing in the tree may be turned, because Roblox does not clip turned things, so it is
-- all straight blocks with their corners cut off.
local Theme = require(script.Parent.Parent.Theme)
local Ui = require(script.Parent.Parent.Ui)

export type Plate = { root: Frame, paint: (Color3, Color3) -> () } -- its face, then its lower edge

local LIP = 8
local Shapes = {}

-- A block `size` wide and high around (x, y) from the middle of `parent`.
function Shapes.block(parent: Instance, x: number, y: number, size: number): Frame
	return Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, x, 0.5, y),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = Theme.white,
		Parent = parent,
	})
end

-- A slab for a chamber of this radius, on a darker lower edge. `grow` is added all round, for an outline.
function Shapes.plate(radius: number, grow: number, props: Ui.Props?): Plate
	local half, cut = radius * 0.94 + grow, math.floor(radius * 0.24)
	local lip, face = Ui.slab(Theme.ink, cut), Ui.slab(Theme.ink, cut, { ZIndex = 1 })
	local root = Ui.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(half * 2, half * 2),
	}, { face :: GuiObject, lip })
	lip.Position += UDim2.fromOffset(0, LIP)
	Ui.apply(root, props)
	return {
		root = root,
		paint = function(color: Color3, edge: Color3)
			face.BackgroundColor3, lip.BackgroundColor3 = color, edge
		end,
	}
end

-- The i-th of `count` places along the sides of a square, `half` from its middle, clockwise from the top.
function Shapes.round(i: number, count: number, half: number): Vector2
	local way = ((i - 1) / count * 8 + 1) % 8 -- in halves of a side, from the upper left corner
	local side, on = way // 2, (way % 2 - 1) * half
	if side == 0 then
		return Vector2.new(on, -half)
	elseif side == 1 then
		return Vector2.new(half, on)
	elseif side == 2 then
		return Vector2.new(-on, half)
	end
	return Vector2.new(-half, -on)
end
return Shapes
