--!strict
-- What a player gets for beating another player's base, and what the beaten one can do about it. The winner takes a share
-- of the goods waiting there as Sugar, never more than a few minutes of their own income, and sells better for a while.
-- The loser may take revenge, which pays more. Pairs of friends gain little: a base has nothing to take for half an hour
-- after it was beaten, a pair counts a few times a day, and the defender has to lose soldiers. Numbers: Config/Raids.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Raids = require(Shared.Config.Raids)
local Economy = require(Shared.Logic.Economy)
local Protection = require(Shared.Logic.Protection)
local Clock = require(Shared.Util.Clock)
local Format = require(Shared.Util.Format)
local Bus = require(Server.Bus)
local Every = require(Server.Every)
local World = require(Server.World)
local BuildingService = require(script.Parent.BuildingService)
local ColonyService = require(script.Parent.ColonyService)
local TerritoryService = require(script.Parent.TerritoryService)
type Colony = ColonyService.Colony

local S = Raids.spoils
local SpoilsService = {}
local pairsOf: { [string]: { number } } = {} -- "winner>loser" -> when it paid. Outlives a visit, so rejoining resets nothing
local beatenTill: { [string]: number } = {} -- by user id, for the same reason

local function publish(colony: Colony)
	local at = beatenTill[colony.id]
	World.set({ "plots", colony.slot, "beatenTill" }, if at and at > Clock.now() then at else nil)
end

local function recent(winner: Colony, loser: Colony, now: number): { number }
	local key = `{winner.id}>{loser.id}`
	local times = pairsOf[key] or {}
	pairsOf[key] = times
	while times[1] and now - times[1] >= S.PAIR_TIME do
		table.remove(times, 1)
	end
	return times
end

local function endRevenge(colony: Colony)
	if colony.data.derived.revenge then
		colony:derive("revenge", nil)
		colony:setSource("revenge", {})
	end
end

local function grantRevenge(loser: Colony, winner: Colony, now: number)
	loser:derive("revenge", {
		id = winner.id,
		name = winner.displayName,
		place = "home_" .. winner.slot,
		ends = now + S.REVENGE_TIME,
	})
	loser:setSource("revenge", { { stat = "conquer.speed", op = "pct", value = S.REVENGE_SPEED } })
end

-- Why beating this base pays nothing, or nil.
local function worthless(
	winner: Colony,
	loser: Colony,
	fallen: number,
	revenge: boolean,
	now: number
): string?
	if World.areMates(winner.id, loser.id) or Protection.on(loser.data) then
		return "No prize for beating friends"
	elseif TerritoryService.outclasses(winner, loser) then
		return "No prize: they are far weaker than you"
	elseif #recent(winner, loser, now) >= S.PAIR_DAY then
		return "No more prizes from them today"
	elseif revenge then
		return nil
	elseif (beatenTill[loser.id] or 0) > now then
		return "No prize: this base was beaten a short while ago"
	elseif fallen < S.FALLEN then
		return "No prize: nobody defended this base"
	end
	return nil
end

local function onConquered(winner: Colony, place: string, from: string?, fallen: number)
	local slot = place:match("^home_(%d+)$")
	local loser = if slot then ColonyService.bySlot(slot) else nil
	if not loser or loser.wild or loser == winner or from ~= loser.id then -- also when somebody else held it
		return
	end
	local now = Clock.now()
	local owed = winner.data.derived.revenge
	local revenge = owed ~= nil and owed.id == loser.id and owed.ends > now
	local reason = worthless(winner, loser, fallen, revenge, now)
	if reason then
		winner:toast("info", reason)
		return
	end
	table.insert(recent(winner, loser, now), now)
	-- the loser never loses more than the winner is allowed to get
	local worth = Economy.waitingWorth(loser.data, now)
	local most = Economy.packSugar(winner.data, S.prize.floor, S.prize.minutes / 60)
	local sugar = math.floor(math.min(worth * S.SHARE, most))
	if worth > 0 then
		BuildingService.rob(loser, sugar / worth)
	end
	if revenge then
		sugar = math.floor(sugar * S.REVENGE_TIMES)
		endRevenge(winner)
	else
		grantRevenge(loser, winner, now) -- and no revenge for a revenge, or it would never end
	end
	winner:give("sugar", sugar)
	winner:setSource("spoils", { { stat = "income", op = "pct", value = S.BOOST } })
	winner:derive("spoils", now + S.BOOST_TIME)
	winner:toast(
		"reward",
		`{if revenge then "Revenge" else "Base beaten"}! +{Format.short(sugar)} Sugar, and +{math.round(
			S.BOOST * 100
		)}% on every sale for {S.BOOST_TIME // 60} min`
	)
	Bus.metric:Fire(winner, "rout", 1)
	beatenTill[loser.id] = now + S.COOLDOWN
	publish(loser)
end

local function tick(colony: Colony)
	local derived, now = colony.data.derived, Clock.now()
	if derived.spoils and derived.spoils <= now then
		colony:derive("spoils", nil)
		colony:setSource("spoils", {})
	end
	local revenge = derived.revenge
	if revenge and (revenge.ends <= now or not ColonyService.byId(revenge.id)) then
		endRevenge(colony)
	end
	if World.root.plots[colony.slot].beatenTill and (beatenTill[colony.id] or 0) <= now then
		beatenTill[colony.id] = nil
		publish(colony)
	end
end

function SpoilsService.Init()
	Bus.joined:Connect(publish)
	Bus.conquered:Connect(onConquered)
end

function SpoilsService.Start()
	Every(1, tick)
end
return SpoilsService
