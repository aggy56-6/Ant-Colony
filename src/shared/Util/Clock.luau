--!strict
-- One time source for saved timestamps, server logic and client countdowns: unix seconds, fractional.
local Workspace = game:GetService("Workspace")
local Clock = {}
function Clock.now(): number
	return Workspace:GetServerTimeNow()
end
return Clock
