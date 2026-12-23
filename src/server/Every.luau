--!strict
-- Repeating work for every player's colony, or with `wild` for everyone in the yard. Each colony runs in its own thread, so one failure can't stop the rest.
local Server = script.Parent
local ColonyService = require(Server.Services.ColonyService)
type Colony = ColonyService.Colony

return function(seconds: number, fn: (Colony) -> (), wild: boolean?)
	task.spawn(function()
		while true do
			task.wait(seconds)
			local colonies: { [any]: Colony } = if wild then ColonyService.everyone() else ColonyService.all()
			for _, colony in table.clone(colonies) do
				task.spawn(fn, colony)
			end
		end
	end)
end
