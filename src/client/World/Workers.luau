--!strict
-- Worker ants to borrow and give back: the crews at foragers and the strollers in the base share one pool, so ants that
-- come, go or change detail make no new parts. Also how they handle a load.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Ants = require(Shared.Models.Ants)
local Kit = require(Shared.Models.Kit)

local LOAD = 16 -- Pose.Kind.Load
local SPARE = 24 -- kept of each kind
local Workers = {
	HANDLING = 1.7, -- seconds to set a load down or pick one up
	NEAR = 45, -- studs beyond which these small ants move every second frame
}
type Entry = { key: string, cargo: { BasePart } }
local spare: { [string]: { Ants.Rig } } = {}
local entries: { [Ants.Rig]: Entry } = {}

-- lod as in Ants.build: 1 full, 3 jointed, 2 a few parts.
function Workers.take(look: string, colony: Color3, scale: number, lod: number, parent: Instance): Ants.Rig
	local key = `{look}|{colony:ToHex()}|{scale}|{lod}`
	local free = spare[key]
	local rig = if free then table.remove(free) else nil
	if not rig then
		local made = Ants.build(look, colony, scale, lod)
		local cargo: { BasePart } = {}
		if look == "worker_crumb" then
			for i, joint in made.joints do
				if joint and joint.kind == LOAD then
					table.insert(cargo, made.parts[i])
				end
			end
			if lod == 2 then
				table.insert(cargo, made.parts[#made.parts]) -- unjointed: the load is built last
			end
		end
		entries[made] = { key = key, cargo = cargo }
		rig = made
	end
	local ready = rig :: Ants.Rig
	ready.model.Parent = parent
	return ready
end

-- The lump it carries takes the colour of what it is made of.
function Workers.tint(rig: Ants.Rig, color: Color3)
	for i, part in entries[rig].cargo do
		part.Color = if i % 2 == 1 then color else Kit.shade(color, -0.2)
	end
end

function Workers.give(rig: Ants.Rig)
	local key = entries[rig].key
	local free = spare[key]
	if not free then
		free = {}
		spare[key] = free
	end
	if #free < SPARE then
		(rig.model :: any).Parent = nil
		table.insert(free, rig)
	else
		entries[rig] = nil
		rig.model:Destroy()
	end
end

-- How far along a load is, `since` seconds after the ant began to take it up or put it down: 1 on its back, 0 on the
-- ground, -1 in the ground.
function Workers.carried(taking: boolean, since: number): number
	local k = since / Workers.HANDLING
	if taking then
		return if k < 0.38 then k / 0.38 - 1 elseif k < 0.5 then 0 else math.min(1, k * 2 - 1)
	end
	return if k < 0.5 then 1 - k * 2 elseif k < 0.62 then 0 else math.max(-1, (0.62 - k) / 0.38)
end
return Workers
