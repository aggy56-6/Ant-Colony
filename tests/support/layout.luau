-- Lays out the headless client's interface the way Roblox does: scales, padding, lists, grids, scroll areas, automatic
-- sizes and the real widths of the letters. Fills in AbsolutePosition and AbsoluteSize, which the harness otherwise
-- leaves at "the whole screen". The same rules as tools/preview/ui/page.js, which draws them; change both.
--   layout(h, player)          every ScreenGui of a player; returns them as nodes, see `Node`
--   layout.TextFit             the game's own text measuring
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Glyphs = require("../../src/client/UI/Glyphs")
local V2 = roblox.Vector2

local TextFit = luau.load(fs.readFile("src/client/UI/TextFit.luau"), {
	debugName = "TextFit",
	environment = {
		script = { Parent = {} },
		require = function()
			return Glyphs
		end,
	},
})()

-- inst, class, name; x, y, w, h = its rectangle on the screen; q = pixels of the screen to one of its own;
-- pad = { left, top, right, bottom }; kids = what is visible in it, in the order it is laid out;
-- canvas = { w, h } of a scroll area; size = the letters' height in pixels
export type Node = { [string]: any }

-- An unset property costs the harness a trip to the real instance, so every class is asked once.
local defaults = {}
local function get(inst, key)
	local value = inst._props[key]
	if value ~= nil then
		return value
	end
	local class = defaults[inst._class]
	if not class then
		class = {}
		defaults[inst._class] = class
	end
	value = class[key]
	if value == nil then
		value = inst[key]
		class[key] = value
	end
	return value
end

local function read(inst): Node
	local node = {
		inst = inst,
		class = inst._class,
		name = inst.Name,
		kids = {},
		x = 0,
		y = 0,
		w = 0,
		h = 0,
		q = 1,
		pad = { 0, 0, 0, 0 },
	}
	for i, child in inst._children do
		local isa = child._info.isa
		if isa.GuiObject then
			if get(child, "Visible") then
				local kid = read(child)
				kid.order, kid.index = get(child, "LayoutOrder"), i
				table.insert(node.kids, kid)
			end
		elseif isa.UIBase then
			node[child._class] = child
		end
	end
	if inst._info.isa.GuiObject then
		node.text = if inst._info.p.Text then get(inst, "Text") else nil
		if inst._class == "TextBox" and node.text == "" then
			node.text = get(inst, "PlaceholderText")
		end
		node.face = if node.text and tostring(get(inst, "FontFace").Family):find("Nunito")
			then "body"
			else "display"
		node.auto = get(inst, "AutomaticSize").Name
	else
		node.auto = "None"
	end
	if node.UIListLayout or node.UIGridLayout then
		table.sort(node.kids, function(a, b)
			return if a.order ~= b.order then a.order < b.order else a.index < b.index
		end)
	end
	return node
end

-- The height of the letters in the node's own pixels, in a box this big.
local function letters(node: Node, w: number, h: number): number
	local inst = node.inst
	if not get(inst, "TextScaled") then
		return get(inst, "TextSize")
	end
	local limit = node.UITextSizeConstraint
	return TextFit.size(node.text, w, h, if limit then limit.MaxTextSize else 100, node.face)
end

local function baseSize(node: Node, pw: number, ph: number, q: number): (number, number)
	local size, k = get(node.inst, "Size"), if node.UIScale then node.UIScale.Scale else 1
	local w, h = (pw * size.X.Scale + size.X.Offset * q) * k, (ph * size.Y.Scale + size.Y.Offset * q) * k
	local limit = node.UISizeConstraint
	if limit then
		local least, most = get(limit, "MinSize"), get(limit, "MaxSize")
		w = math.min(math.max(w, least.X * q * k), most.X * q * k)
		h = math.min(math.max(h, least.Y * q * k), most.Y * q * k)
	end
	local ratio = node.UIAspectRatioConstraint
	if ratio then
		if w / h > ratio.AspectRatio then
			w = h * ratio.AspectRatio
		else
			h = w / ratio.AspectRatio
		end
	end
	return w, h
end

local SHIFT = { Left = 0, Center = 0.5, Right = 1, Top = 0, Bottom = 1 }
local fill

-- Gives the children their place in a room of iw x ih that starts at px, py. Returns how much they take up.
local function place(node: Node, iw, ih, q, px, py): (number, number)
	local kids = node.kids
	local grid, list = node.UIGridLayout, node.UIListLayout
	if grid then
		local cell, gap = get(grid, "CellSize"), get(grid, "CellPadding")
		local cw, ch = cell.X.Scale * iw + cell.X.Offset * q, cell.Y.Scale * ih + cell.Y.Offset * q
		local gx, gy = gap.X.Scale * iw + gap.X.Offset * q, gap.Y.Scale * ih + gap.Y.Offset * q
		local per = math.max(1, (iw + gx + 0.01) // (cw + gx))
		local most = get(grid, "FillDirectionMaxCells")
		per = if most > 0 then math.min(per, most) else per
		local rows = math.ceil(#kids / per)
		local rowW = math.min(per, #kids) * (cw + gx) - gx
		local x0 = (iw - rowW) * SHIFT[get(grid, "HorizontalAlignment").Name]
		for i, kid in kids do
			local k = if kid.UIScale then kid.UIScale.Scale else 1
			fill(kid, cw * k, ch * k, q)
			kid.w, kid.h = cw * k, ch * k
			kid.x = px + x0 + (i - 1) % per * (cw + gx)
			kid.y = py + (i - 1) // per * (ch + gy)
		end
		return math.max(0, rowW), math.max(0, rows * (ch + gy) - gy)
	elseif list then
		local flat = get(list, "FillDirection").Name == "Horizontal"
		local along, across = if flat then "w" else "h", if flat then "h" else "w"
		local room, side = if flat then iw else ih, if flat then ih else iw
		local gap = get(list, "Padding").Scale * room + get(list, "Padding").Offset * q
		local lines, run = { {} }, 0
		local wraps = get(list, "Wraps")
		for _, kid in kids do
			local w, h = baseSize(kid, iw, ih, q)
			kid.w, kid.h = fill(kid, w, h, q)
			if wraps and #lines[#lines] > 0 and run + kid[along] > room + 0.5 then
				table.insert(lines, {})
				run = 0
			end
			table.insert(lines[#lines], kid)
			run += kid[along] + gap
		end
		local shift = SHIFT[get(list, if flat then "HorizontalAlignment" else "VerticalAlignment").Name]
		local lean = SHIFT[get(list, if flat then "VerticalAlignment" else "HorizontalAlignment").Name]
		local spreads = flat and get(list, "HorizontalFlex").Name == "SpaceBetween"
		local cross, longest = 0, 0
		for _, line in lines do
			local total, thick = -gap, 0
			for _, kid in line do
				total += kid[along] + gap
				thick = math.max(thick, kid[across])
			end
			longest = math.max(longest, total)
			local spread = if spreads and #line > 1 then (room - total) / (#line - 1) else 0
			local at = if spread ~= 0 then 0 else (room - total) * shift
			for _, kid in line do
				local off = if #lines > 1
					then cross + (thick - kid[across]) * lean
					else (side - kid[across]) * lean
				kid.x, kid.y = px + (if flat then at else off), py + (if flat then off else at)
				at += kid[along] + gap + spread
			end
			cross += thick + gap
		end
		cross -= gap
		longest, cross = math.max(0, longest), math.max(0, cross)
		return if flat then longest else cross, if flat then cross else longest
	end
	local ex, ey = 0, 0
	for _, kid in kids do
		local bw, bh = baseSize(kid, iw, ih, q)
		local w, h = fill(kid, bw, bh, q)
		local at, anchor = get(kid.inst, "Position"), get(kid.inst, "AnchorPoint")
		kid.w, kid.h = w, h
		kid.x = px + at.X.Scale * iw + at.X.Offset * q - anchor.X * w
		kid.y = py + at.Y.Scale * ih + at.Y.Offset * q - anchor.Y * h
		ex, ey = math.max(ex, kid.x + w - px), math.max(ey, kid.y + h - py)
	end
	return ex, ey
end

-- Arranges what is in a box of w x h and returns the size it ends up with. `outer` is the scale around it.
function fill(node: Node, w: number, h: number, outer: number): (number, number)
	local q = outer * (if node.UIScale then node.UIScale.Scale else 1)
	node.q = q
	local left, top, right, bottom = 0, 0, 0, 0
	local pad = node.UIPadding
	if pad then
		local function px(side, whole)
			local value = get(pad, side)
			return value.Scale * whole + value.Offset * q
		end
		left, right = px("PaddingLeft", w), px("PaddingRight", w)
		top, bottom = px("PaddingTop", h), px("PaddingBottom", h)
		node.pad = { left, top, right, bottom }
	end
	local iw, ih = math.max(0, w - left - right), math.max(0, h - top - bottom)
	if node.class == "ScrollingFrame" then
		local canvas, auto = get(node.inst, "CanvasSize"), get(node.inst, "AutomaticCanvasSize").Name
		local autoX, autoY = auto:find("X") ~= nil, auto:find("Y") ~= nil
		local cw, ch = place(node, iw, ih, q, left, top)
		local function needs(): (number, number)
			return math.max(if autoX then cw + left + right else 0, canvas.X.Scale * w + canvas.X.Offset * q),
				math.max(if autoY then ch + top + bottom else 0, canvas.Y.Scale * h + canvas.Y.Offset * q)
		end
		local needX, needY = needs()
		if needY > h + 0.5 and get(node.inst, "VerticalScrollBarInset").Name ~= "None" then
			iw -= get(node.inst, "ScrollBarThickness") * q
		end
		iw = math.max(iw, needX - left - right)
		if not autoY then
			ih = math.max(ih, needY - top - bottom)
		end
		cw, ch = place(node, iw, ih, q, left, top)
		needX, needY = needs()
		node.canvas = { math.max(w, needX), math.max(h, needY) }
		return w, h
	end
	local ax, ay = node.auto == "X" or node.auto == "XY", node.auto == "Y" or node.auto == "XY"
	if node.text and (ax or ay) then
		local size = letters(node, iw / q, ih / q) * q
		local wraps = get(node.inst, "TextWrapped") and not ax
		local lines, wide = TextFit.lines(node.text, size, if wraps then iw else math.huge, node.face)
		w = if ax then math.max(w, wide + left + right) else w
		h = if ay then math.max(h, lines * size + top + bottom) else h
		iw, ih = w - left - right, h - top - bottom
	end
	local cw, ch = place(node, iw, ih, q, left, top)
	if ax or ay then
		w = if ax then math.max(w, cw + left + right) else w
		h = if ay then math.max(h, ch + top + bottom) else h
		place(node, math.max(0, w - left - right), math.max(0, h - top - bottom), q, left, top)
	end
	return w, h
end

local function settle(node: Node, x: number, y: number)
	node.x += x
	node.y += y
	local inst = node.inst
	inst._props.AbsolutePosition, inst._props.AbsoluteSize = V2.new(node.x, node.y), V2.new(node.w, node.h)
	x, y = node.x, node.y
	if node.canvas then
		local at = get(inst, "CanvasPosition")
		x -= math.clamp(at.X, 0, node.canvas[1] - node.w)
		y -= math.clamp(at.Y, 0, node.canvas[2] - node.h)
	end
	if node.text then
		local pad = node.pad
		node.size = letters(node, (node.w - pad[1] - pad[3]) / node.q, (node.h - pad[2] - pad[4]) / node.q)
			* node.q
	end
	for _, kid in node.kids do
		settle(kid, x, y)
	end
end

local function layout(h, player): { Node }
	local guis = {}
	for i, gui in player.PlayerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled then
			local node = read(gui)
			node.w, node.h, node.index = h.viewport.X, h.viewport.Y, i
			fill(node, node.w, node.h, 1)
			settle(node, 0, 0)
			table.insert(guis, node)
		end
	end
	table.sort(guis, function(a, b)
		local m, n = get(a.inst, "DisplayOrder"), get(b.inst, "DisplayOrder")
		return if m ~= n then m < n else a.index < b.index
	end)
	return guis
end

return setmetatable({ TextFit = TextFit, get = get }, {
	__call = function(_, h, player)
		return layout(h, player)
	end,
})
