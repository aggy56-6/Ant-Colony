--!strict
-- Pays for the goals in Config/Goals, in order.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Goals = require(ReplicatedStorage.Shared.Config.Goals)
local ColonyService = require(script.Parent.ColonyService)

local GoalService = {}

function GoalService.Start()
	ColonyService.handle("ClaimGoal", function(colony, id)
		local goal = Goals.current(colony.data :: any)
		if not goal or goal.id ~= id then
			return false, "That isn't your goal right now"
		elseif goal.have(colony.data :: any) < goal.need then
			return false, "Not there yet"
		end
		colony:set({ "claims", Goals.claimKey(id) }, true)
		colony:give("amber", goal.amber)
		return true, { amber = goal.amber }
	end)
end
return GoalService
