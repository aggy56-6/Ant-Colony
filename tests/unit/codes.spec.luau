-- docs/CODES.md is what the owner hands out from, so it must say the same as the game.
local fs = require("@lune/fs")
local Harness = require("../harness")
local h = Harness.new()
local Shop = h:shared("Config/Shop")

local function reward(row)
	local parts = {}
	for key, value in { Amber = row.amber or 0, Sugar = row.sugar or 0 } do
		if value > 0 then
			table.insert(parts, `{value} {key}`)
		end
	end
	table.sort(parts)
	return table.concat(parts, ", ")
end

return {
	["the document lists every code with its reward"] = function(t)
		local listed = {}
		for code, gives in fs.readFile("docs/CODES.md"):gmatch("| `(%u+)` | ([^|]+) |") do
			local parts = gives:gsub("(%d),(%d)", "%1%2"):split(", ")
			table.sort(parts)
			listed[code] = table.concat(parts, ", ")
		end
		for code, row in Shop.codes do
			t.eq(listed[code], reward(row), code)
			listed[code] = nil
		end
		t.eq(next(listed), nil)
	end,
	["FIRSTDIG gives 50 Amber"] = function(t)
		t.eq(Shop.codes.FIRSTDIG.amber, 50)
	end,
}
