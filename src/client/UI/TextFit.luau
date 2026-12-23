--!strict
-- Makes words fit their box. Roblox's own TextScaled fills a box to the last pixel, and under a UIScale, which our whole
-- interface sits in, it rounds afterwards: the last word or line then no longer fits and is not drawn at all. So the
-- largest size is worked out here from the width of the letters, with some room to spare.
local Glyphs = require(script.Parent.Glyphs)

local WIDE, TALL = 0.96, 0.94 -- the share of a box that words may fill
local OTHER = 900 -- width of anything the table lacks: accents, arrows, the Robux sign
local AGAIN = 0.25 -- seconds between two looks at boxes that keep moving

local TextFit = { WIDE = WIDE, TALL = TALL }

export type Face = "display" | "body"

-- In thousandths of the text size.
local function units(word: string, face: Face): number
	local widths: { number } = if face == "body" then Glyphs.body else Glyphs.display
	local total = 0
	for i = 1, #word do
		local byte = string.byte(word, i)
		if byte < 127 then
			total += widths[byte - 31] or 0
		elseif byte >= 192 then -- first byte of a longer character
			total += OTHER
		end
	end
	return total
end

-- Colour marks and the like take no room.
local function plain(text: string): string
	return if text:find("<", 1, true) then (text:gsub("<[^>]+>", "")) else text
end

function TextFit.width(text: string, size: number, face: Face?): number
	return units(plain(text), face or "display") * size / 1000
end

-- How many lines the text takes in a box this wide, and the width of the longest one or of a word that is wider still.
function TextFit.lines(text: string, size: number, width: number, face: Face?): (number, number)
	local face_: Face = face or "display"
	local room = width / size * 1000
	local space = units(" ", face_)
	local count, longest = 0, 0
	for _, paragraph in plain(text):split("\n") do
		count += 1
		local run = 0
		for _, word in paragraph:split(" ") do
			local w = units(word, face_)
			if run > 0 and run + space + w > room then
				count += 1
				run = w
			else
				run += (if run > 0 then space else 0) + w
			end
			longest = math.max(longest, run)
		end
	end
	return count, longest * size / 1000
end

-- The largest size up to `max` at which the whole text fits, on as many lines as there is room for.
function TextFit.size(text: string, width: number, height: number, max: number, face: Face?): number
	local w, h = width * WIDE, height * TALL
	for size = math.floor(max), 2, -1 do
		local count, longest = TextFit.lines(text, size, w, face)
		if longest <= w and count * size <= h then
			return size
		end
	end
	return 1
end

-- What the UIScales around a label come to; nil outside a ScreenGui. Signs in the world have no UIScale, and their size
-- in pixels changes with every step, so there Roblox's own scaling does the better job.
local function scaleOf(label: Instance): number?
	local scale = 1
	local at: Instance? = label
	while at do
		if at:IsA("LayerCollector") then
			return if at:IsA("ScreenGui") then scale else nil
		end
		local own = at:FindFirstChildOfClass("UIScale")
		if own then
			scale *= (own :: UIScale).Scale
		end
		at = at.Parent
	end
	return nil
end

type Entry = { limit: UITextSizeConstraint, max: number }
local dirty: { [TextLabel]: Entry } = {}
local running = false

local function fit(label: TextLabel, entry: Entry)
	local scale = scaleOf(label)
	local room = label.AbsoluteSize
	if not scale or scale <= 0 or room.X < 1 or room.Y < 1 then
		return
	end
	local width, height = room.X / scale, room.Y / scale
	local pad = label:FindFirstChildOfClass("UIPadding") :: any
	if pad then
		width -= pad.PaddingLeft.Offset + pad.PaddingRight.Offset
		height -= pad.PaddingTop.Offset + pad.PaddingBottom.Offset
	end
	local family = label.FontFace.Family :: any
	local face: Face = if tostring(family):find("Nunito", 1, true) then "body" else "display"
	local size = TextFit.size(label.Text, width, height, entry.max, face)
	if entry.limit.MaxTextSize ~= size then
		entry.limit.MaxTextSize = size
	end
end

local function flush()
	while next(dirty) do
		local now = dirty
		dirty = {}
		for label, entry in now do
			fit(label, entry)
		end
		task.wait(AGAIN) -- while a window springs open its boxes change every frame
	end
	running = false
end

-- Keeps the text of a TextScaled label within its box, whatever is written there and however large the box becomes.
function TextFit.watch(label: TextLabel, max: number)
	local limit = Instance.new("UITextSizeConstraint")
	limit.Name = "Fit" -- the previewer knows it by this name
	limit.MinTextSize = 1 -- small words can still be read from nearby, missing ones never
	limit.MaxTextSize = max
	limit.Parent = label
	local entry = { limit = limit, max = max }
	local function look()
		dirty[label] = entry
		if not running then
			running = true
			task.defer(flush)
		end
	end
	label:GetPropertyChangedSignal("Text"):Connect(look)
	label:GetPropertyChangedSignal("AbsoluteSize"):Connect(look)
end
return TextFit
