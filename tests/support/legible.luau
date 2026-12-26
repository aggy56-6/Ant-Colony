-- What a player could not read on the headless client's screen: words that are cut off, too small, hidden or lie under
-- something. The same rules as `audit` in tools/preview/ui/page.js (which does not know "faint"), measured with the game's own letter widths.
--   legible(h, player, touch) -> { { kind, much, text, path } }
local contrast = require("./contrast")
local layout = require("./layout")
local TextFit, get = layout.TextFit, layout.get

local LEGIBLE = { mouse = 9.5, touch = 9 } -- pixels of the screen; a phone's are finer
local LARGE = 14 / 1080 -- of the height of a large screen: people sit further from those
local SAFE_WIDE, SAFE_TALL = TextFit.WIDE, TextFit.TALL -- Roblox rounds letters, so words need a little room to spare
local FAR = 1e6
local SHIFT = { Left = 0, Center = 0.5, Right = 1, Top = 0, Bottom = 1 }
-- decoration, and the line through an old price
local SKIP = { Pattern = true, Bricks = true, Leaving = true, Burst = true, Twinkle = true, Strike = true }

local function cut(a, b)
	local x, y = math.max(a[1], b[1]), math.max(a[2], b[2])
	return {
		x,
		y,
		math.max(0, math.min(a[1] + a[3], b[1] + b[3]) - x),
		math.max(0, math.min(a[2] + a[4], b[2] + b[4]) - y),
	}
end
local function area(r)
	return r[3] * r[4]
end

return function(h, player, touch)
	local found, painted = {}, {}
	local least = if touch then LEGIBLE.touch else math.max(LEGIBLE.mouse, h.viewport.Y * LARGE)
	local screen = { 0, 0, h.viewport.X, h.viewport.Y }
	for _, gui in layout(h, player) do
		local things = {} -- in the order they are painted
		-- `clip` is what can be seen now, `reach` what can be scrolled into sight
		local function walk(node, clip, reach, path, seen, scrolled, parent)
			local inst, w, h_ = node.inst, node.w, node.h
			if SKIP[node.name] then
				return
			end
			path ..= "/" .. node.name
			local function say(kind, much, text)
				-- the Instinct Tree is dragged and zoomed by the player
				if kind == "cut" or not path:find("/Ground/", 1, true) then
					table.insert(found, { kind = kind, much = much, text = text, path = path })
				end
			end
			local box = { node.x, node.y, w, h_ }
			if inst._info.isa.GuiButton and touch and not scrolled and get(inst, "Selectable") then
				local side = math.min(w, h_)
				if side < (if path:find("^/Windows") then 31.5 else 41.5) then
					say("small button", string.format("%.0fx%.0f", w, h_), "")
				end
			end
			local thing = {
				node = node,
				path = path,
				clip = cut(box, clip),
				solid = seen * (1 - get(inst, "BackgroundTransparency")) > 0.6,
				parent = parent,
				turned = get(inst, "Rotation") ~= 0,
				say = say,
			}
			local alpha = 1 - get(inst, "BackgroundTransparency")
			if node.name == "Sheen" then
				alpha = 0 -- a glint is over at once
			end
			if alpha > 0.02 or node.UIStroke and not node.text or inst:GetAttribute("Color") then
				thing.surface = contrast.surface(thing, seen)
			end
			local text = node.text
			if text and text:find("[%w\195-\223]") and seen * (1 - get(inst, "TextTransparency")) > 0.1 then
				local pad, size = node.pad, node.size
				local iw, ih = w - pad[1] - pad[3], h_ - pad[2] - pad[4]
				local wraps = get(inst, "TextWrapped") or get(inst, "TextScaled")
				local lines, wide = TextFit.lines(text, size, if wraps then iw else math.huge)
				local limit = node.UITextSizeConstraint
				local fits = limit ~= nil and limit.Name == "Fit"
				if size < least then
					local most = (if limit then limit.MaxTextSize else get(inst, "TextSize")) * node.q
					say("tiny", string.format("%.1fpx of %.0f in %.0fx%.0f", size, most, iw, ih), text)
				end
				if not node.auto:find("X") and node.auto ~= "XY" and not fits then
					if wraps then
						local safe, word = TextFit.lines(text, size, iw * SAFE_WIDE)
						if word > iw * SAFE_WIDE then
							say("broken", string.format("%.0f of %.0fpx", word, iw), text)
						elseif not node.auto:find("Y") then
							local spare = if safe == 1 and not get(inst, "TextScaled") then size * 0.1 else 0
							if safe * size > ih * SAFE_TALL + spare then
								say("tall", string.format("%.0f of %.0fpx", safe * size, ih), text)
							end
						end
					elseif wide > iw * SAFE_WIDE then
						say(
							if wide > iw then "cut" else "tight",
							string.format("%.0f of %.0fpx", wide, iw),
							text
						)
					end
				end
				local tall = lines * size
				local at = {
					box[1] + pad[1] + (iw - wide) * SHIFT[get(inst, "TextXAlignment").Name] + 1,
					-- the letters themselves are lower than their line
					box[2] + pad[2] + (ih - tall) * SHIFT[get(inst, "TextYAlignment").Name] + size * 0.16,
					wide - 2,
					tall - size * 0.3,
				}
				local inside = area(cut(at, reach))
				if inside < area(at) * 0.97 then
					local lost = string.format("%.0f%%", 100 - inside / area(at) * 100)
					say(if inside == 0 then "hidden" else "clipped", lost, text)
				end
				-- words beside a picture grow with what they say: they may still not leave their button
				local holder = parent
				while holder and not holder.node.inst._info.isa.GuiButton do
					holder = holder.parent
				end
				if holder and path:find("/Face/", 1, true) and wide > holder.node.w * 1.02 then
					say("spills", string.format("%.0f of %.0fpx", wide, holder.node.w), text)
				end
				thing.text, thing.at = text, cut(at, clip)
			end
			table.insert(things, thing)
			table.insert(painted, thing)
			local within, far = clip, reach
			if node.canvas then
				local sx, sy = node.canvas[1] > w + 1, node.canvas[2] > h_ + 1
				within = cut(box, clip)
				local left = if sx then -FAR else math.max(reach[1], box[1])
				local top = if sy then -FAR else math.max(reach[2], box[2])
				local right = if sx then FAR else math.min(reach[1] + reach[3], box[1] + w)
				local bottom = if sy then FAR else math.min(reach[2] + reach[4], box[2] + h_)
				far = { left, top, right - left, bottom - top }
				scrolled = scrolled or sx or sy
			elseif get(inst, "ClipsDescendants") then
				within, far = cut(box, clip), cut(box, reach)
			end
			for _, kid in node.kids do
				kid.z = get(kid.inst, "ZIndex")
			end
			local kids = table.clone(node.kids)
			table.sort(kids, function(a, b)
				return if a.z ~= b.z then a.z < b.z else a.index < b.index
			end)
			for _, kid in kids do
				walk(kid, within, far, path, seen, scrolled, thing)
			end
		end
		for _, node in gui.kids do
			walk(node, screen, screen, "/" .. gui.name, 1, false, nil)
		end
		local solid = {}
		for i, b in things do
			if (b.solid or b.text and not b.turned) and area(b.clip) > 0 then
				b.place = i
				table.insert(solid, b)
			end
		end
		for i, a in things do
			if not a.text or a.turned or area(a.at) < 1 then
				continue
			end
			local bare, over = 1, {}
			for _, b in solid do
				if b.place <= i then
					continue
				end
				local inside = b.parent
				while inside and inside ~= a do
					inside = inside.parent
				end
				if inside then
					continue
				end
				if b.solid then
					local part = area(cut(a.at, b.clip)) / area(a.at)
					if part > 0.02 then
						bare = math.min(bare, 1 - part)
						if part > 0.9 then -- meant to be covered
							bare = 0
							break
						end
						table.insert(over, { "under", string.format("%.0f%% %s", part * 100, b.path) })
					end
				end
				if b.text and not b.turned then
					local both = area(cut(a.at, b.at)) / math.min(area(a.at), area(b.at))
					if both > 0.04 then
						table.insert(over, { "over text", string.format("%.0f%% %s", both * 100, b.text) })
					end
				end
			end
			if bare > 0 then
				for n = 1, math.min(2, #over) do
					a.say(over[n][1], over[n][2], a.text)
				end
			end
		end
	end
	contrast.check(painted)
	return found
end
