--!strict
-- Land goes free the moment its holder leaves. This remembers what that was and, when they come back, offers once what
-- nobody owns by then: one press, no fight, and nothing to win by it (`Bus.territoryChanged` says so, and no "capture" is
-- counted). It is written down while they play, so a crash loses nothing. TerritoryService decides what is free.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Server = script.Parent.Parent
local Types = require(Shared.Types)
local Game = require(Shared.Config.Game)
local Territories = require(Shared.Config.Territories)
local Walkthroughs = require(Shared.Config.Walkthroughs)
local Protection = require(Shared.Logic.Protection)
local Clock = require(Shared.Util.Clock)
local Bus = require(Server.Bus)
local Every = require(Server.Every)
local ColonyService = require(script.Parent.ColonyService)
local TerritoryService = require(script.Parent.TerritoryService)
type Colony = ColonyService.Colony

local LOOK = 1 -- seconds between two looks at what is still free
local BACK = Territories.BACK

local LandService = {}
local ends: { [Colony]: number } = {} -- until when the offer stands

-- Places in front of a plot belong to its sector, so they move along when the player gets another plot: the same place as
-- seen from there. All others are the same for everybody.
function LandService.near(id: string, from: string, to: string): string
	local def = Territories.byId[id]
	local a, b = tonumber(from), tonumber(to)
	local slot = tonumber(Protection.slotOf(def) or "")
	if not a or not b or not slot then
		return id
	end
	return (id:gsub("%d+$", tostring((slot - 1 + b - a) % Game.MAX_PLAYERS + 1)))
end

local function size(map: { [string]: any }): number
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end

local function worth(id: string): number
	return Territories.worth(Territories.kinds[Territories.byId[id].kind])
end

-- Every place of the offer, the most valuable first, and what is in its way.
local function look(colony: Colony, till: number): Types.LandOffer
	local saved = colony.data.landBack
	local ids: { string } = {}
	for id in saved.offer do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		return if worth(a) == worth(b) then a < b else worth(a) > worth(b)
	end)
	-- never more than one can hold, nor than flew when they left: coming back is no way to grow
	local room = math.min(math.floor(colony:stat("conquer.cap")), saved.most)
		- TerritoryService.countHeld(colony.id)
	local offer: Types.LandOffer = { places = {}, free = 0, ends = till }
	for _, id in ids do
		local was = saved.offer[id]
		local why: string?, by: string? = "lost", nil
		if was ~= "" then
			why, by = TerritoryService.unfree(colony, id)
		end
		if why == nil and offer.free >= room then
			why = "room"
		elseif why == nil then
			why = "free"
			offer.free += 1
		end
		if why ~= "yours" and why ~= "left" then
			table.insert(offer.places, {
				id = id,
				was = if was ~= id and was ~= "" then was else nil,
				state = why :: string,
				by = by,
			})
		end
	end
	return offer
end

local function same(a: Types.LandOffer?, b: Types.LandOffer): boolean
	if not a or a.ends ~= b.ends or #a.places ~= #b.places then
		return false
	end
	for i, place in a.places do
		local other = b.places[i]
		if place.id ~= other.id or place.state ~= other.state or place.by ~= other.by then
			return false
		end
	end
	return true
end

-- The offer is over: taken, turned down or too late.
local function forget(colony: Colony)
	ends[colony] = nil
	colony:set({ "landBack", "offer" }, {})
	colony:derive("landBack", nil)
end

local function step(colony: Colony)
	local saved, now = colony.data.landBack, Clock.now()
	if next(saved.offer) == nil then -- nothing to say, or a prestige has just thrown it away
		ends[colony] = nil
		colony:derive("landBack", nil)
		return
	elseif not colony.ready or now < saved.nextAt then
		return
	elseif Walkthroughs.opening(colony.data) then
		return -- nobody could look at it yet
	end
	local till = ends[colony] or now + BACK.OFFER
	ends[colony] = till
	if now >= till then
		forget(colony)
		return
	end
	local offer = look(colony, till)
	if #offer.places == 0 then
		forget(colony) -- they won it all back by themselves
	elseif not same(colony.data.derived.landBack, offer) then
		colony:derive("landBack", offer)
	end
end

local function answer(colony: Colony, yes: boolean): (boolean, any?)
	local offer = colony.data.derived.landBack
	if not offer or Clock.now() >= offer.ends then
		return false, "That offer is over"
	elseif not yes then
		forget(colony)
		return true, 0
	end
	local count = 0
	for _, place in look(colony, offer.ends).places do
		if place.state == "free" and TerritoryService.takeBack(colony, place.id) then
			count += 1
		end
	end
	if count == 0 then
		step(colony)
		return false, "Somebody was faster. That land is not free any more"
	end
	colony:set({ "landBack", "nextAt" }, Clock.now() + BACK.REST)
	forget(colony)
	return true, count
end

function LandService.Init()
	Bus.territoryChanged:Connect(function(id: string, owner: string?, old: string?)
		for who, holds in { [owner or ""] = true, [old or ""] = false } do
			local colony = ColonyService.byId(who)
			if colony then
				if colony.data.landBack.slot ~= colony.slot then -- a prestige has emptied it
					colony:set({ "landBack", "slot" }, colony.slot)
				end
				colony:set({ "landBack", "held", id }, if holds then true else nil)
			end
		end
	end)
	-- its flags have just come down, which is no reason to forget them
	Bus.landFreed:Connect(function(colony: Colony, places: { [string]: boolean })
		if not colony.wild then
			colony:set({ "landBack", "held" }, places)
			colony:set({ "landBack", "leftAt" }, Clock.now())
		end
	end)
	Bus.joined:Connect(function(colony: Colony)
		local saved, now = colony.data.landBack, Clock.now()
		local offer: { [string]: string } = {}
		local most = 0
		if next(saved.held) then
			for id, quiet in saved.held do
				if Territories.byId[id] then
					-- "" = lost while leaving
					offer[LandService.near(id, saved.slot, colony.slot)] = if quiet then id else ""
					most += if quiet then 1 else 0
				end
			end
			saved.leftAt = math.max(saved.leftAt, colony.data.lastSeen)
		else -- the last visit was too short for an answer
			for id, was in saved.offer do
				if Territories.byId[id] then
					offer[LandService.near(id, saved.slot, colony.slot)] = was
				end
			end
			most = saved.most
		end
		if most == 0 and size(offer) > 0 and next(saved.held) == nil or now - saved.leftAt > BACK.KEEP then
			offer, most = {}, 0
		end
		colony:set({ "landBack" }, {
			slot = colony.slot,
			held = {},
			offer = offer,
			most = most,
			leftAt = saved.leftAt,
			nextAt = saved.nextAt,
		})
	end)
	Bus.leaving:Connect(function(colony: Colony)
		ends[colony] = nil
	end)
end

function LandService.Start()
	Every(LOOK, step)
	ColonyService.handle("TakeLandBack", answer)
end
return LandService
