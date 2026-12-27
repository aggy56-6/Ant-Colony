--!strict
-- How long until a gift of Config/PlayGifts can be opened. The server counts in steps of a few seconds; this runs on
-- between them, so that a countdown ticks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Client = script.Parent.Parent
local PlayGifts = require(ReplicatedStorage.Shared.Config.PlayGifts)
local State = require(Client.State)

local GiftClock = {}
local heard, at = -1, 0

-- Seconds, at least 1 until the server agrees.
function GiftClock.left(index: number): number
	local seconds = State.me.playGifts.seconds
	if seconds ~= heard then
		heard, at = seconds, os.clock()
	end
	local since = math.min(PlayGifts.TICK, os.clock() - at)
	return math.max(1, PlayGifts.list[index].at * 60 - seconds - since)
end

-- Minutes as one says them: "15 min", "2 hours"
function GiftClock.name(index: number): string
	local minutes = PlayGifts.list[index].at
	return if minutes < 60
		then `{minutes} min`
		elseif minutes == 60 then "1 hour"
		elseif minutes % 60 == 0 then `{minutes // 60} hours`
		else `{minutes / 60} hours`
end
return GiftClock
