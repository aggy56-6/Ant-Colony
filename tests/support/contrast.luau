-- Words and one-coloured marks that stand out too little from what is really behind them.
--   contrast.surface(thing, seen)   what it paints; put it into `surface` of each thing
--   contrast.check(things)          calls `say` of each thing that fails
-- `things` is everything on the screen in the order it is painted, from tests/support/legible. Behind each word a few
-- points are looked at: every surface painted before it is laid over the next, with its transparency, rounded corners,
-- turn, outline and gradient. An outline round the letters counts as what is behind them. Pictures and models are
-- looked through, except printed rays (Scenery), whose colour is known.
local layout = require("./layout")
local get = layout.get

local SMALL, LARGE, DIM = 4.5, 3, 2.5
local LARGE_FROM = 18.5 -- pixels high; the font is a bold one
local WORLD = { { 0.62, 0.79, 0.88 }, { 0.2, 0.28, 0.13 } } -- sky, and grass in the shade: words must survive both
local ACROSS, DOWN = { 0.03, 0.15, 0.27, 0.39, 0.5, 0.61, 0.73, 0.85, 0.97 }, { 0.2, 0.5, 0.8 }
local FEW = 0.12 -- so many of the points may fail: the edge of a sunbeam

local function light(c)
	local sum = 0
	for i, share in { 0.2126, 0.7152, 0.0722 } do
		local v = c[i]
		sum += share * (if v <= 0.04045 then v / 12.92 else ((v + 0.055) / 1.055) ^ 2.4)
	end
	return sum
end
local function ratio(a, b)
	local m, n = light(a), light(b)
	return (math.max(m, n) + 0.05) / (math.min(m, n) + 0.05)
end
local function rgb(c)
	return { c.R, c.G, c.B }
end
local function hex(c)
	return string.format("#%02x%02x%02x", c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5)
end
-- The colour of a gradient at a share of its way
local function along(gradient, share)
	local keys = get(gradient, "Color").Keypoints
	for i = 2, #keys do
		local a, b = keys[i - 1], keys[i]
		if share <= b.Time or i == #keys then
			local k = math.clamp((share - a.Time) / math.max(1e-6, b.Time - a.Time), 0, 1)
			local m, n = a.Value, b.Value
			return { m.R + (n.R - m.R) * k, m.G + (n.G - m.G) * k, m.B + (n.B - m.B) * k }
		end
	end
	return rgb(keys[1].Value)
end
-- A colour under a gradient, and how much of it the gradient lets show
local function tinted(color, gradient, u, v)
	if not gradient or get(gradient, "Enabled") == false then
		return color, 1
	end
	local turn = math.rad(get(gradient, "Rotation"))
	local share = 0.5 + (u - 0.5) * math.cos(turn) + (v - 0.5) * math.sin(turn)
	share += get(gradient, "Offset").X * math.cos(turn) * -1 + get(gradient, "Offset").Y * math.sin(turn) * -1
	share = math.clamp(share, 0, 1)
	local g = along(gradient, share)
	local clear, keys = 0, get(gradient, "Transparency").Keypoints
	for i = 2, #keys do
		local a, b = keys[i - 1], keys[i]
		if share <= b.Time or i == #keys then
			local k = math.clamp((share - a.Time) / math.max(1e-6, b.Time - a.Time), 0, 1)
			clear = a.Value + (b.Value - a.Value) * k
			break
		end
	end
	return { color[1] * g[1], color[2] * g[2], color[3] * g[3] }, 1 - clear
end

-- What `thing` paints at a point of the screen: a colour and how much of it covers, or nothing.
local function paint(thing, x, y)
	local s, clip = thing.surface, thing.clip
	if
		x < clip[1] - s.rim
		or y < clip[2] - s.rim
		or x > clip[1] + clip[3] + s.rim
		or y > clip[2] + clip[4] + s.rim
	then
		return nil, 0
	end
	local dx, dy = x - s.cx, y - s.cy
	if s.turn ~= 0 then
		local c, n = math.cos(-s.turn), math.sin(-s.turn)
		dx, dy = dx * c - dy * n, dx * n + dy * c
	end
	local px, py = math.abs(dx) - s.w / 2, math.abs(dy) - s.h / 2 -- beyond the edge when above 0
	local r = s.round
	local out = if r > 0
			and px > -r
			and py > -r
		then math.sqrt((px + r) ^ 2 + (py + r) ^ 2) - r
		else math.max(px, py)
	if out <= 0 then
		local color, shown = tinted(s.color, s.gradient, dx / s.w + 0.5, dy / s.h + 0.5)
		return color, s.alpha * shown
	elseif out <= s.rim then
		return s.rimColor, s.rimAlpha
	end
	return nil, 0
end
local function surfaceOf(thing, seen)
	local node = thing.node
	local inst = node.inst
	local rays = inst:GetAttribute("Color")
	local alpha = if rays then 1 else seen * (1 - get(inst, "BackgroundTransparency"))
	local s = {
		cx = node.x + node.w / 2,
		cy = node.y + node.h / 2,
		w = math.max(node.w, 0.01),
		h = math.max(node.h, 0.01),
		turn = math.rad(get(inst, "Rotation")),
		color = rgb(rays or get(inst, "BackgroundColor3")),
		alpha = alpha,
		gradient = node.UIGradient,
		round = 0,
		rim = 0,
		rays = rays ~= nil,
	}
	if node.UICorner then
		local c = get(node.UICorner, "CornerRadius")
		s.round =
			math.min(math.min(node.w, node.h) * c.Scale + c.Offset * node.q, math.min(node.w, node.h) / 2)
	end
	local stroke = node.UIStroke
	if stroke and get(stroke, "Enabled") ~= false and not node.text then
		s.rim = get(stroke, "Thickness") * node.q
		s.rimColor, s.rimAlpha = rgb(get(stroke, "Color")), seen * (1 - get(stroke, "Transparency"))
	end
	return s
end

-- Every colour there can be behind a point: rays may or may not reach it, and the world may be bright or dark.
local function behind(things, before, x, y)
	local found, solid = {}, true
	for _, world in WORLD do
		for _, ray in { true, false } do
			local left, sum, rayed, deep = 1, { 0, 0, 0 }, false, false
			for i = before, 1, -1 do
				local thing = things[i]
				if not thing.surface then
					continue
				end
				local color, alpha = paint(thing, x, y)
				if not color or alpha < 0.02 then
					continue
				end
				if thing.surface.rays then
					rayed = true
					if not ray then
						continue
					end
				end
				for n = 1, 3 do
					sum[n] += color[n] * alpha * left
				end
				left *= 1 - alpha
				if left < 0.02 then
					deep = true
					break
				end
			end
			if not deep then
				solid = false
				for n = 1, 3 do
					sum[n] += world[n] * left
				end
			end
			table.insert(found, sum)
			if not rayed then
				break
			end
		end
		if solid then
			break
		end
	end
	return found
end

-- The least contrast that all but a few points have, and the colour there.
local function worst(things, before, at, colors)
	local all = {}
	for _, u in ACROSS do
		for _, v in DOWN do
			local low, where = math.huge, nil
			for _, back in behind(things, before, at[1] + at[3] * u, at[2] + at[4] * v) do
				local best = 0
				for _, color in colors do
					best = math.max(best, ratio(color, back))
				end
				if best < low then
					low, where = best, back
				end
			end
			table.insert(all, { low, where })
		end
	end
	table.sort(all, function(a, b)
		return a[1] < b[1]
	end)
	local pick = all[math.floor(#all * FEW) + 1]
	return pick[1], pick[2]
end

local function dimmed(thing)
	local up = thing
	while up do
		if up.node.inst:GetAttribute("Dim") then
			return true
		end
		up = up.parent
	end
	return false
end

local function check(things)
	for i, thing in things do
		if thing.hush then
			continue
		end
		local node = thing.node
		local inst = node.inst
		if thing.at and thing.at[3] >= 1 and thing.at[4] >= 1 then
			local empty = inst._class == "TextBox" and get(inst, "Text") == ""
			local color = rgb(get(inst, if empty then "PlaceholderColor3" else "TextColor3"))
			color = tinted(color, node.UIGradient, 0.5, 0.5)
			local need = if dimmed(thing) or empty
				then DIM
				elseif node.size >= LARGE_FROM then LARGE
				else SMALL
			local stroke = node.UIStroke
			if
				stroke
				and get(stroke, "Transparency") < 0.4
				and get(stroke, "Thickness") * node.q >= 0.7
				and ratio(color, rgb(get(stroke, "Color"))) >= need
			then
				continue
			end
			local seen = 1 - get(inst, "TextTransparency")
			local low, back = worst(things, i, thing.at, { color })
			if seen < 0.95 then -- it lets some of that through
				local mixed = {}
				for n = 1, 3 do
					mixed[n] = color[n] * seen + back[n] * (1 - seen)
				end
				need, low = DIM, ratio(mixed, back)
			end
			if low < need then
				thing.say(
					"faint",
					string.format("%.1f of %.1f, %s on %s", low, need, hex(color), hex(back)),
					thing.text
				)
			end
		elseif node.name:find("^Mark%l") and thing.clip[3] >= 4 and thing.clip[4] >= 4 then
			local colors = {}
			for _, kid in node.kids do
				table.insert(colors, rgb(get(kid.inst, "BackgroundColor3")))
			end
			if #colors > 0 then
				local low, back = worst(things, i, thing.clip, colors)
				local need = if dimmed(thing) then 1.8 else DIM
				if low < need then
					thing.say(
						"faint",
						string.format("%.1f of %.1f, %s on %s", low, need, hex(colors[1]), hex(back)),
						node.name
					)
				end
			end
		end
	end
end
return { check = check, surface = surfaceOf }
