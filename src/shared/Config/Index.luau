--!strict
-- The collection book: own a building once and it is discovered for good. A finished page raises income for ever.
local Types = require(script.Parent.Parent.Types)
local Buildings = require(script.Parent.Buildings)
local Rarity = require(script.Parent.Rarity)

export type Page = { id: string, items: { Types.BuildingDef }, bonus: number }
local BONUS = {
	Common = 0.02,
	Uncommon = 0.03,
	Rare = 0.05,
	Epic = 0.08,
	Legendary = 0.12,
	Mythic = 0.15,
	Secret = 0.2,
	Divine = 0.25,
	Titan = 0.3,
} :: { [string]: number }

local Index = { pages = {} :: { Page }, total = 0 }
for _, rarity in Rarity.order do
	local items: { Types.BuildingDef } = {}
	for _, def in Buildings.list do
		if def.rarity == rarity then
			table.insert(items, def)
		end
	end
	if #items > 0 then
		table.insert(Index.pages, { id = rarity, items = items, bonus = BONUS[rarity] })
		Index.total += #items
	end
end

function Index.found(page: Page, seen: { [string]: boolean }): number
	local n = 0
	for _, def in page.items do
		n += if seen[def.id] then 1 else 0
	end
	return n
end
-- Income bonus from every finished page.
function Index.bonus(seen: { [string]: boolean }): number
	local total = 0
	for _, page in Index.pages do
		if Index.found(page, seen) == #page.items then
			total += page.bonus
		end
	end
	return total
end
return Index
