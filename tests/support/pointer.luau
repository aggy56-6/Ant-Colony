-- A mouse or a finger on the headless client's screen, with Roblox's way through the interface: a click belongs to the
-- topmost button under the pointer, and frames let it pass, also with `Active` on, which only keeps it from the world.
--   local pointer = Pointer.new(h, player)
--   pointer.at(x, y, touch)    the topmost button, text box or scroll area there, or nil. For a finger any Active frame
--                              counts too, even one inside the button it is meant for: that button then hears nothing.
--                              A mouse gets through it (devforum.roblox.com/t/4044311).
--   pointer.press(from, to, kind, held)   down at one point, up at another after `held` seconds; a click if it is the same
-- What is where is read once; after a change call pointer.look().
local roblox = require("@lune/roblox")
local layout = require("./layout")

local Enum, V2, V3 = roblox.Enum, roblox.Vector2, roblox.Vector3
local get = layout.get
local Pointer = {}

function Pointer.new(h, player)
	local self = {}
	local targets = {} -- in the order they are painted

	function self.look()
		table.clear(targets)
		local function walk(node, clip)
			local inst = node.inst
			local isa = inst._info.isa
			if isa.GuiObject and not get(inst, "Interactable") then
				return
			end
			local x, y = math.max(clip[1], node.x), math.max(clip[2], node.y)
			local r, b = math.min(clip[3], node.x + node.w), math.min(clip[4], node.y + node.h)
			local solid = isa.GuiButton or isa.TextBox or isa.ScrollingFrame
			if solid or isa.GuiObject and get(inst, "Active") then
				table.insert(targets, { inst = inst, x = x, y = y, r = r, b = b, solid = solid })
			end
			if isa.ScrollingFrame or isa.GuiObject and get(inst, "ClipsDescendants") then
				clip = { x, y, r, b }
			end
			local kids = {}
			for i, kid in node.kids do
				kids[i] = { node = kid, z = get(kid.inst, "ZIndex"), i = kid.index }
			end
			table.sort(kids, function(p, q)
				return if p.z ~= q.z then p.z < q.z else p.i < q.i
			end)
			for _, kid in kids do
				walk(kid.node, clip)
			end
		end
		for _, gui in layout(h, player) do
			walk(gui, { 0, 0, h.viewport.X, h.viewport.Y })
		end
	end

	function self.at(x, y, touch)
		for i = #targets, 1, -1 do
			local t = targets[i]
			if (touch or t.solid) and x >= t.x and y >= t.y and x <= t.r and y <= t.b then
				return t.inst
			end
		end
		return nil
	end

	-- `kind`: MouseButton1 unless told otherwise
	function self.press(from, to, kind, held)
		kind, to = kind or Enum.UserInputType.MouseButton1, to or from
		local function v3(at)
			return V3.new(at.X, at.Y, 0)
		end
		local finger = kind == Enum.UserInputType.Touch
		local under = self.at(from.X, from.Y, finger)
		local input = h:input(kind, "Begin", v3(from))
		if under and under:IsA("GuiButton") then
			h:fire(under, "MouseButton1Down", from.X, from.Y)
		end
		if held then
			h:advance(held)
		end
		if to ~= from then
			for i = 1, 6 do
				local at = v3(from:Lerp(to, i / 6))
				if kind == Enum.UserInputType.Touch then
					h:input(kind, "Change", at, input)
				else
					h:input(Enum.UserInputType.MouseMovement, "Change", at)
				end
				h:advance(1 / 60, 1 / 60)
			end
		end
		local over = self.at(to.X, to.Y, finger)
		h:input(kind, "End", v3(to), input)
		if over and over:IsA("GuiButton") then
			h:fire(over, "MouseButton1Up", to.X, to.Y)
			if over == under then
				h:fire(over, "Activated", input, 1)
			end
		end
		return over == under and over or nil
	end

	-- Points spread over a node's rectangle, `every` pixels apart.
	function self.grid(inst, every)
		local at, size, points = inst.AbsolutePosition, inst.AbsoluteSize, {}
		for x = at.X + 4, at.X + size.X - 4, every do
			for y = at.Y + 4, at.Y + size.Y - 4, every do
				if x > 0 and y > 0 and x < h.viewport.X and y < h.viewport.Y then
					table.insert(points, V2.new(x, y))
				end
			end
		end
		return points
	end
	self.look()
	return self
end
return Pointer
