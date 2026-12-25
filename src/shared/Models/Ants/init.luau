--!strict
-- Creature models. Rest pose: feet on y = 0, facing -Z, an "ant" at scale 1 is about 4 studs long.
--   local rig = Ants.build("soldier", colour, 1)      -- rig.model holds anchored parts; parent and move them yourself
--   Ants.pose(rig, rootCFrame, time, state, out)      -- one world CFrame per part, ready for workspace:BulkMoveTo
local Types = require(script.Parent.Parent.Types)
local Falls = require(script.Falls)
local Gait = require(script.Gait)
local Pose = require(script.Pose)
local Reactions = require(script.Reactions)
local Rigger = require(script.Rigger)

export type Rig = Pose.Rig
export type State = Pose.State
export type Way = Falls.Way
export type Gait = Gait.Gait

local builders: { [string]: (Rigger.Rigger) -> Pose.Rig } = {}
for _, group in
	{
		require(script.Formicids).builders,
		require(script.Beetles).builders,
		require(script.Fliers).builders,
		require(script.Hunters).builders,
		require(script.Night).builders,
		require(script.Festive).builders,
		require(script.Reborn).builders,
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
	-- hatching and dying: the way the whole creature moves, see Falls
	falls = Falls,
	follow = Gait.follow,
	SCOOP = Reactions.SCOOP,
	TOSS_AT = Reactions.TOSS_AT,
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

-- Where a shot leaves the creature, relative to its root, at the moment of the strike; nil for those that do not shoot.
function Ants.muzzle(rig: Rig): Vector3?
	local kind = rig.nature.muzzle
	local best: number?, reach = nil, -math.huge
	for i, joint in rig.joints do
		-- the outermost part of the last such joint: a nozzle, a sting, a lantern
		if joint and joint.kind == kind then
			local far = math.abs(rig.rest[i].Position.Z) + rig.owner[i] * 100
			if far > reach then
				best, reach = i, far
			end
		end
	end
	if not best then
		return nil
	end
	local out: { CFrame } = {}
	Pose.apply(rig, CFrame.identity, 0, { moving = 0, attack = Pose.STRIKE_AT, fly = false }, out)
	return out[best].Position
end

return Ants
