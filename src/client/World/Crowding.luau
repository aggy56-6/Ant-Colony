--!strict
-- Which labels over the player's buildings are shown whole, which shrink to a round picture and which give way, so that
-- no two lie over each other. Pure: sizes and places in pixels, worked out from the camera.

export type Item = {
	key: string,
	x: number, -- where its foot is on the screen
	y: number,
	distance: number, -- studs from the camera
	wide: number, -- of the whole label
	tall: number,
	dot: number, -- across the round picture
	urgent: number, -- 0 calm, 1 nearly full, 2 full
	first: boolean, -- the one the collect key is about
	whole: boolean, -- near enough for the whole label
	was: string?, -- what it showed until now
}
export type Box = { x1: number, y1: number, x2: number, y2: number }

local GAP = 3 -- pixels between two labels
-- What already shows may overlap this much before it gives way, or labels would flip back and forth while walking.
local HOLD, NEARER = 0.75, 0.85

local Crowding = {}

local function box(item: Item, wide: number, tall: number): Box
	return { x1 = item.x - wide / 2, y1 = item.y - tall, x2 = item.x + wide / 2, y2 = item.y }
end

local function free(at: Box, taken: { Box }, share: number): boolean
	local cutX = (at.x2 - at.x1) * (1 - share) / 2 - GAP
	local cutY = (at.y2 - at.y1) * (1 - share) / 2 - GAP
	for _, other in taken do
		if
			at.x1 + cutX < other.x2
			and at.x2 - cutX > other.x1
			and at.y1 + cutY < other.y2
			and at.y2 - cutY > other.y1
		then
			return false
		end
	end
	return true
end

local function rank(item: Item): number
	return if item.first then -1 elseif item.was == "whole" then item.distance * NEARER else item.distance
end

-- "whole" or "dot" for each key; nothing for those that give way. At most `wholes` and `dots` of them. `bars`: what the
-- interface has there already, and `half` of the screen's width: a label that would stick out over its edge shrinks.
function Crowding.arrange(
	items: { Item },
	wholes: number,
	dots: number,
	bars: { Box }?,
	half: number?
): { [string]: string }
	local out: { [string]: string } = {}
	local taken: { Box } = {}
	local fixed: { Box } = bars or {}
	local function cut(item: Item): boolean
		return half ~= nil and math.abs(item.x) < half and math.abs(item.x) + item.wide / 2 > half
	end
	table.sort(items, function(a, b)
		local ra, rb = rank(a), rank(b)
		return if ra == rb then a.key < b.key else ra < rb
	end)
	for _, item in items do
		if wholes > 0 and item.whole and not cut(item) then
			local at = box(item, item.wide, item.tall)
			if free(at, fixed, 1) and free(at, taken, if item.was == "whole" then HOLD else 1) then
				out[item.key] = "whole"
				table.insert(taken, at)
				wholes -= 1
			end
		end
	end
	-- what is full may push a calm one aside
	for urgent = 2, 0, -1 do
		for _, item in items do
			if dots > 0 and item.urgent == urgent and not out[item.key] then
				local at = box(item, item.dot, item.dot)
				if free(at, fixed, 1) and free(at, taken, if item.was then HOLD else 1) then
					out[item.key] = "dot"
					table.insert(taken, at)
					dots -= 1
				end
			end
		end
	end
	return out
end
return Crowding
