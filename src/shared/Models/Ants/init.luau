--!strict
-- Creature models. Rest pose: feet on y = 0, facing -Z, an "ant" at scale 1 is about 4 studs long.
--   local rig = Ants.build("soldier", colour, 1)      -- rig.model holds anchored parts; parent and move them yourself
--   Ants.pose(rig, rootCFrame, time, state, out)      -- one world CFrame per part, ready for workspace:BulkMoveTo
local Types = require(script.Parent.Parent.Types)
local Pose = require(script.Pose)
local Rigger = require(script.Rigger)

export type Rig = Pose.Rig
export type State = Pose.State

local builders: { [string]: (Rigger.Rigger) -> Pose.Rig } = {}
for _, group in
	{
		require(script.Formicids).builders,
		require(script.Beetles).builders,
		require(script.Fliers).builders,
		require(script.Hunters).builders,
	}
do
	for key, builder in group do
		builders[key] = builder
	end
end

local Ants = {
	pose = Pose.apply,
	strike = Pose.strike,
	STRIKE_AT = Pose.STRIKE_AT,
	keys = {} :: { string },
}
for key in builders do
	table.insert(Ants.keys, key)
end
table.sort(Ants.keys)

-- Units that share a model may still have their own look, stored under the unit id.
function Ants.keyFor(def: Types.UnitDef): string
	return if builders[def.id] then def.id else def.model
end

-- lod 1 = full detail (default), 2 = at most 5 parts for distant units, 3 = the middle one for crowds: jointed and
-- walking like the full version, without feet, plates and glints (about two thirds of the parts).
function Ants.build(key: string, colony: Color3, scale: number, lod: number?): Rig
	local builder = builders[key] or error("no creature model " .. key)
	return builder(
		Rigger.new(key, colony, scale, if lod == 2 then "far" elseif lod == 3 then "middle" else "full", 1.2)
	)
end

return Ants
