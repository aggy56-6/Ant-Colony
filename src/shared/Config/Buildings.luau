--!strict
-- Single index over every placeable thing.
local Types = require(script.Parent.Parent.Types)

local Buildings = { list = {} :: { Types.BuildingDef }, byId = {} :: { [string]: Types.BuildingDef } }
local sources: { { Types.BuildingDef } } = {
	require(script.Parent.Foragers),
	require(script.Parent.Chambers),
	require(script.Parent.Barracks),
	require(script.Parent.Specials),
	require(script.Parent.Rebirths),
}
for _, source in sources do
	for _, def in source do
		assert(not Buildings.byId[def.id], "duplicate building id " .. def.id)
		table.insert(Buildings.list, def)
		Buildings.byId[def.id] = def
	end
end

-- True for anything a worker can staff, including crafted upgrades whose kind is "special".
function Buildings.isForager(def: Types.BuildingDef): boolean
	return def.material ~= nil
end

function Buildings.get(id: string): Types.BuildingDef
	return Buildings.byId[id] or error("unknown building " .. id)
end
return Buildings
