--!strict
-- Helps a device that cannot hold 30 frames a second. It takes away smoothness where it is hardest to notice (distant
-- creatures, decoration in the interface) and never a thing: what is shown stays the same. A device that keeps up never
-- leaves level 1. "Low detail" is the player's own switch and wins wherever it asks for less.
local RunService = game:GetService("RunService")
local Motion = require(script.Parent.UI.Motion)

local LEVELS = {
	{ smooth = 110, crowd = 1, slower = 1 },
	{ smooth = 60, crowd = 0.65, slower = 1.5 },
	{ smooth = 35, crowd = 0.4, slower = 2 },
}
local WINDOW = 2 -- seconds averaged into one verdict
local SLOW, FINE = 27, 29 -- frames a second. Not higher: phones capped at 30 have nothing to gain
local STRIKES = 3 -- slow windows in a row before helping
local PATIENCE, LONGEST = 15, 480 -- fine windows in a row before helping less
local HICCUP = 0.25 -- a longer frame is loading or another program, not a slow device

local Pace = {
	level = 1,
	smooth = LEVELS[1].smooth, -- studs within which creatures move every frame
	crowd = LEVELS[1].crowd, -- share of the usual number of jointed creatures
}
local seconds, frames = 0, 0
local slow, fine = 0, 0
local patience = PATIENCE

local function set(level: number)
	local now = LEVELS[level]
	Pace.level, Pace.smooth, Pace.crowd = level, now.smooth, now.crowd
	Motion.slower = now.slower
	slow, fine = 0, 0
end

-- One frame that took `dt` seconds.
function Pace.step(dt: number)
	if dt > HICCUP then
		return
	end
	seconds += dt
	frames += 1
	if seconds < WINDOW then
		return
	end
	local rate = frames / seconds
	seconds, frames = 0, 0
	slow = if rate < SLOW then slow + 1 else 0
	fine = if rate >= FINE then fine + 1 else 0
	if slow >= STRIKES and Pace.level < #LEVELS then
		set(Pace.level + 1)
		patience = math.min(LONGEST, patience * 2) -- each time it was needed again, wait longer before trying without
	elseif fine >= patience and Pace.level > 1 then
		set(Pace.level - 1)
	end
end

function Pace.Start()
	RunService.Heartbeat:Connect(Pace.step)
end
return Pace
