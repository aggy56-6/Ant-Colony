--!strict
-- Benefits for subscribers of Roblox Plus and of the older Premium. Roblox's answer is read off the player and followed
-- while they play, so subscribing in the middle of a visit works at once. `member.was` remembers the last answer: the
-- time away is worked out at joining, when Roblox may not have told the server yet.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Members = require(Shared.Config.Members)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local World = require(Server.World)
local ColonyService = require(script.Parent.ColonyService)
type Colony = ColonyService.Colony

local PROPERTIES = { "HasRobloxSubscription", "MembershipType" }

local MemberService = {}
local pretended: { [Colony]: boolean } = {} -- for trying it out: Studio always answers no

local function subscribed(colony: Colony): boolean
	local pretend = pretended[colony]
	if pretend ~= nil then
		return pretend
	end
	local player: any = colony.player
	local ok, plus = pcall(function()
		return player.HasRobloxSubscription
	end)
	return ok and plus == true or player.MembershipType == Enum.MembershipType.Premium
end

local function apply(colony: Colony, member: boolean)
	colony:derive("member", member)
	colony:setSource("member", if member then Members.modifiers else {})
	World.set({ "plots", colony.slot, "member" }, if member then true else nil)
	if colony.data.member.was ~= member then
		colony:set({ "member", "was" }, member)
	end
end

local function look(colony: Colony)
	if ColonyService.get(colony.player) ~= colony then
		return
	end
	local member = subscribed(colony)
	if member ~= colony.data.derived.member then
		apply(colony, member)
		if member then
			colony:toast("reward", "Your member benefits are on. Thank you!")
		end
	end
end

function MemberService.pretend(colony: Colony, member: boolean)
	pretended[colony] = member
	look(colony)
end

-- Today's gift, if there is one. Returns the Amber.
function MemberService.gift(colony: Colony): number
	if not colony.data.derived.member or not Members.waiting(colony.data, Clock.now()) then
		return 0
	end
	colony:set({ "member", "day" }, Clock.now() // 86400)
	colony:give("amber", Members.AMBER)
	return Members.AMBER
end

function MemberService.Start()
	Bus.settled:Connect(function(colony: Colony)
		if colony.wild then
			return
		end
		apply(colony, colony.data.member.was or subscribed(colony))
		for _, property in PROPERTIES do
			pcall(function()
				(colony.player :: any):GetPropertyChangedSignal(property):Connect(function()
					look(colony)
				end)
			end)
		end
		task.delay(Members.WAIT, look, colony)
	end)
	Bus.left:Connect(function(colony: Colony)
		pretended[colony] = nil
	end)
	ColonyService.handle("ClaimMember", function(colony)
		local amber = MemberService.gift(colony)
		if amber == 0 then
			return false, if colony.data.derived.member then "Come back tomorrow" else "For members only"
		end
		return true, amber
	end)
end
return MemberService
