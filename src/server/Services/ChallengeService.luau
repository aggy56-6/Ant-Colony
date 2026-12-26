--!strict
-- Lifetime challenges: remembers what a colony had at its best and pays every step of Config/Challenges once.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Challenges = require(Shared.Config.Challenges)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local Every = require(Server.Every)
local ColonyService = require(script.Parent.ColonyService)
type Colony = ColonyService.Colony

local LOOK = 3 -- seconds between looks at every colony

local ChallengeService = {}
local told: { [Colony]: { [string]: number } } = {} -- steps the player knows of

local function raise(colony: Colony, name: string, value: number)
	if value > (colony.data.challenges.best[name] or 0) then
		colony:set({ "challenges", "best", name }, value)
	end
end

local function look(colony: Colony)
	local data = colony.data
	for name, measure in Challenges.measures do
		raise(colony, name, measure(data))
	end
	local day = Clock.now() // 86400
	if data.challenges.day < day and Clock.now() - colony.joinedAt >= Challenges.DAY_SECONDS then
		colony:set({ "challenges", "day" }, day)
		raise(colony, "days", (data.challenges.best.days or 0) + 1)
	end
	local known = told[colony]
	local first = known == nil
	if not known then
		known = {}
		told[colony] = known
	end
	for _, c in Challenges.list do
		local reached = Challenges.reached(data, c)
		if reached > (known[c.id] or 0) then
			known[c.id] = reached
			local _, amber = Challenges.waiting(data, c)
			if not first and amber > 0 then
				colony:toast("reward", `Challenge done: {c.name}! Claim {amber} Amber`)
			end
		end
	end
end

ChallengeService.look = look

local function pay(colony: Colony, c: Challenges.Challenge): number
	local steps, amber = Challenges.waiting(colony.data, c)
	if steps > 0 then
		colony:set({ "challenges", "claimed", c.id }, (colony.data.challenges.claimed[c.id] or 0) + steps)
		colony:give("amber", amber)
	end
	return amber
end

function ChallengeService.Start()
	Bus.feat:Connect(function(colony: Colony, metric: string, amount: number)
		if table.find(Challenges.counted, metric) then
			raise(colony, metric, (colony.data.challenges.best[metric] or 0) + amount)
		end
	end)
	Bus.leaving:Connect(function(colony: Colony)
		told[colony] = nil
	end)
	Every(LOOK, function(colony)
		if colony.ready then
			look(colony)
		end
	end)
	ColonyService.handle("ClaimChallenges", function(colony, id: string?)
		if id and not Challenges.byId[id] then
			return false, "No such challenge"
		end
		local amber = 0
		for _, c in Challenges.list do
			if not id or c.id == id then
				amber += pay(colony, c)
			end
		end
		if amber == 0 then
			return false, "Nothing to claim yet"
		end
		return true, { amber = amber }
	end)
end
return ChallengeService
