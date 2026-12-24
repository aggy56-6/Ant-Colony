-- Rough GUI layout for the headless client: fills in AbsolutePosition and AbsoluteSize, which the harness otherwise
-- leaves at "the whole screen". Good enough to know what is scrolled out of sight; tools/preview draws the real thing.
local roblox = require("@lune/roblox")
local V2 = roblox.Vector2

local function childOf(inst, class)
	for _, c in inst._children do
		if c._class == class then
			return c
		end
	end
	return nil
end

local place

-- The room inside an instance: x, y, width, height, scale of its contents.
local function inside(inst, x, y, w, h, scale)
	local pad = childOf(inst, "UIPadding")
	if pad then
		local function px(u, whole)
			return u.Scale * whole + u.Offset * scale
		end
		local l, t = px(pad.PaddingLeft, w), px(pad.PaddingTop, h)
		x, y, w, h = x + l, y + t, w - l - px(pad.PaddingRight, w), h - t - px(pad.PaddingBottom, h)
	end
	return x, y, w, h
end

local function sizeOf(inst, w, h, scale)
	local s = inst.Size
	local own = childOf(inst, "UIScale")
	local k = scale * (if own then own.Scale else 1)
	local ratio = if own then own.Scale else 1
	local across = (s.X.Scale * w) * ratio + s.X.Offset * k
	local down = (s.Y.Scale * h) * ratio + s.Y.Offset * k
	local auto = inst.AutomaticSize.Name
	if auto == "X" or auto == "XY" then
		if inst._info.isa.GuiLabel and inst._info.p.Text then
			across = math.max(across, #inst.Text * inst.TextSize * 0.55 * k)
		else
			local total = 0
			local list = childOf(inst, "UIListLayout")
			local stacked = list ~= nil and list.FillDirection.Name == "Vertical"
			for _, c in inst._children do
				if c._info.isa.GuiObject and c.Visible then
					local wide, tall = sizeOf(c, w, h, k)
					total = if stacked then math.max(total, wide) else total + wide
					down = if auto == "XY" and stacked then down + tall + list.Padding.Offset * k else down
				end
			end
			across = math.max(across, total)
		end
	end
	return across, down, k
end

local function ordered(inst)
	local list = {}
	for i, c in inst._children do
		if c._info.isa.GuiObject and c.Visible then
			table.insert(list, { c = c, order = c.LayoutOrder, i = i })
		end
	end
	table.sort(list, function(a, b)
		return if a.order ~= b.order then a.order < b.order else a.i < b.i
	end)
	return list
end

local function children(inst, x, y, w, h, scale)
	x, y, w, h = inside(inst, x, y, w, h, scale)
	if inst._class == "ScrollingFrame" then
		local at = inst.CanvasPosition
		x, y = x - at.X, y - at.Y
	end
	local list, grid = childOf(inst, "UIListLayout"), childOf(inst, "UIGridLayout")
	if grid then
		local cell, gap = grid.CellSize, grid.CellPadding
		local cw, ch = cell.X.Scale * w + cell.X.Offset * scale, cell.Y.Scale * h + cell.Y.Offset * scale
		local gx, gy = gap.X.Offset * scale, gap.Y.Offset * scale
		local columns = math.max(1, (w + gx + 0.5) // (cw + gx))
		for i, item in ordered(inst) do
			local col, row = (i - 1) % columns, (i - 1) // columns
			place(item.c, x + col * (cw + gx), y + row * (ch + gy), cw, ch, scale)
		end
	elseif list then
		local flat = list.FillDirection.Name == "Horizontal"
		local gap = list.Padding.Offset * scale
		local items = ordered(inst)
		local total = -gap
		for _, item in items do
			item.w, item.h, item.k = sizeOf(item.c, w, h, scale)
			total += gap + (if flat then item.w else item.h)
		end
		local shift = { Center = 0.5, Right = 1, Bottom = 1 }
		local ax = shift[list.HorizontalAlignment.Name] or 0
		local ay = shift[list.VerticalAlignment.Name] or 0
		local at = if flat then x + (w - total) * ax else y + (h - total) * ay
		for _, item in items do
			if flat then
				place(item.c, at, y + (h - item.h) * ay, item.w, item.h, item.k)
				at += item.w + gap
			else
				place(item.c, x + (w - item.w) * ax, at, item.w, item.h, item.k)
				at += item.h + gap
			end
		end
	else
		for _, c in inst._children do
			if c._info.isa.GuiObject and c.Visible then
				local cw, ch, k = sizeOf(c, w, h, scale)
				local p, a = c.Position, c.AnchorPoint
				place(
					c,
					x + p.X.Scale * w + p.X.Offset * scale - a.X * cw,
					y + p.Y.Scale * h + p.Y.Offset * scale - a.Y * ch,
					cw,
					ch,
					k
				)
			end
		end
	end
end

function place(inst, x, y, w, h, scale)
	inst._props.AbsolutePosition, inst._props.AbsoluteSize = V2.new(x, y), V2.new(w, h)
	children(inst, x, y, w, h, scale)
end

-- Lays out every ScreenGui of a player.
return function(h, player)
	for _, gui in player.PlayerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled then
			children(gui, 0, 0, h.viewport.X, h.viewport.Y, 1)
		end
	end
end
