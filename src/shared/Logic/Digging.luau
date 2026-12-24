--!strict
-- How diggers share the dig queue. Everyone takes one job in queue order; spare diggers then double up from the front.
-- Work is counted in digger-seconds: each digger does one a second (more with build.speed), so five on a site take five
-- off the countdown every second.
local Types = require(script.Parent.Parent.Types)
local Game = require(script.Parent.Parent.Config.Game)
local Digging = {}

-- Diggers on each of `jobs` queue positions.
-- With `focus` everybody is on that one job and the others wait.
function Digging.allocate(jobs: number, diggers: number, focus: number?): { number }
	local out: { number } = {}
	for i = 1, jobs do
		out[i] = 0
	end
	if focus then
		out[focus] = diggers
		return out
	end
	for i = 1, jobs do
		out[i] = diggers // jobs + (if i <= diggers % jobs then 1 else 0)
	end
	return out
end

-- Diggers on every site of a colony, by uid, worked out like the server does it. Sites that wait have 0.
function Digging.crews(me: Types.PlayerState): { [string]: number }
	local out: { [string]: number } = {}
	local focus = if me.digFocus then table.find(me.digQueue, me.digFocus) else nil
	for i, count in Digging.allocate(#me.digQueue, me.derived.diggers, focus) do
		out[me.digQueue[i]] = count
	end
	return out
end

-- Work per second done by `count` diggers on one job.
function Digging.speed(count: number, buildSpeed: number): number
	return count * buildSpeed
end

-- Work left at `now` on a building that was given diggers at `lastTick`; one that waits for them keeps what it had.
function Digging.left(b: Types.Building, now: number): number
	local work = b.work or 0
	if b.doneAt and b.doneAt > b.lastTick then
		work *= math.clamp((b.doneAt - now) / (b.doneAt - b.lastTick), 0, 1)
	end
	return work
end

-- 0..1 progress of an unfinished building, for bars on the client.
function Digging.progress(b: Types.Building, def: Types.BuildingDef, now: number): number
	if b.built or def.buildTime <= 0 then
		return 1
	end
	return math.clamp(1 - (if b.work then Digging.left(b, now) else def.buildTime) / def.buildTime, 0, 1)
end

-- True when stashing this unfinished building throws away enough digging to ask first.
function Digging.precious(b: Types.Building, def: Types.BuildingDef, now: number): boolean
	return not b.built and Digging.progress(b, def, now) * def.buildTime >= Game.STASH_ASK
end
return Digging
