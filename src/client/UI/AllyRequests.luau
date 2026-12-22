--!strict
-- Alliance requests waiting for an answer. The server only announces them, so they are remembered here until they lapse.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local LIFETIME = 60
local expires: { [string]: number } = {}
local AllyRequests = { changed = Signal.new() :: Signal.Signal<> }

function AllyRequests.pending(id: string): boolean
	return (expires[id] or 0) > os.clock()
end
function AllyRequests.add(id: string)
	expires[id] = os.clock() + LIFETIME
	AllyRequests.changed:Fire()
	task.delay(LIFETIME + 0.1, function()
		AllyRequests.changed:Fire()
	end)
end
function AllyRequests.clear(id: string)
	expires[id] = nil
	AllyRequests.changed:Fire()
end
return AllyRequests
