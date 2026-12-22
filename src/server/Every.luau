--!strict
-- Repeating work for every loaded colony. Each colony runs in its own thread, so one failure can't stop the rest.
local Server = script.Parent
local ColonyService = require(Server.Services.ColonyService)
type Colony = ColonyService.Colony

return function(seconds: number, fn: (Colony) -> ())
	task.spawn(function()
		while true do
			task.wait(seconds)
			for _, colony in table.clone(ColonyService.all()) do
				task.spawn(fn, colony)
			end
		end
	end)
end
